# Security and Isolation Model — AL-6 Cloud Build API

## 1. Overview
The AL-6 Cloud Build API exposes remote Android project compilation via HTTP. Since build requests accept arbitrary source files and configuration parameters, robust multi-layer isolation safeguards are enforced across the API gateway, execution adapter, and worker environment.

---

## 2. Threat Vector Analysis & Mitigation

| Threat Vector | Potential Impact | Layer | Mitigation Strategy |
| :--- | :--- | :---: | :--- |
| **Path Traversal / File Overwrite** | Malicious paths (e.g. `../../etc/passwd`, `C:\Windows\...`) escaping workspace | API & Materializer | Strict Pydantic validation rejects absolute paths, drive letters, and `..`/`.` segments. AL-5 `safe_relpath` enforces subpath containment. |
| **Denial of Service (Resource Exhaustion)** | Flood of concurrent build requests starving CPU/memory | API Gateway | Atomic `AdmissionControl` (`max_active=1`, `max_in_flight=4`). 5th concurrent request receives immediate `503 Service Unavailable` with `Retry-After: 30`. |
| **Runaway / Fork-Bomb Compilation** | Hanging Gradle daemons consuming resources indefinitely | Subprocess Adapter | Double-layer timeout: worker-level internal Gradle timeout + API outer safety timeout (`timeout_seconds + 60s`). Cross-platform process-tree kill (`taskkill /T /F /PID` on Windows, `os.killpg(SIGKILL)` on POSIX). |
| **Disk Space Exhaustion** | Accumulation of intermediate scratch builds and APK artifacts | File Lifecycle | Adapter-owned `finally` block cleans scratch source tree. Background `artifact-janitor` daemon prunes APKs older than `ARTIFACT_TTL_SECONDS` (default: 3600s). Startup sweep clears stale `bld_*` directories. |
| **Information Disclosure / Secret Leakage** | Host paths or environment credentials leaked in error logs | Log Sanitization | Log tail sanitizer converts OS-specific path separators and strips private host directories before returning response payloads. |
| **Unauthenticated Network Exposure** | Development API exposed to public network | Server Configuration | Development server binds strictly to `127.0.0.1` by default. Production deployments require reverse proxy authentication (documented in Setup Guide). |

---

## 3. Subprocess Isolation Boundary (ADR-005)
1. **Isolated Working Directory**: Each build executes in an independent scratch directory `workspaces/scratch/<build_id>/`.
2. **Explicit Argument Arrays**: Subprocesses are invoked using argument vectors `[sys.executable, script, ...]`, never shell strings (`shell=True` prohibited).
3. **Dedicated Output Staging**: Verified artifacts are staged in `workspaces/outputs/<build_id>/` and served via streaming `FileResponse`.

---

## 4. Lifecycle Invariants
- **Interrupted / Timed-out jobs are NEVER marked `SUCCEEDED`**: Exit codes, stdout JSON parsing, and physical APK existence are all verified.
- **Failures scrub empty directories**: Output directories created prior to materialization failure are cleaned up in adapter `finally` blocks.
- **Restart Invalidation**: In-memory state tracking invalidates active builds upon server restart; unknown IDs cleanly return `404 BUILD_NOT_FOUND`.