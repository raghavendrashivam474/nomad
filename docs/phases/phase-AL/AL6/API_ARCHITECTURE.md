# AL-6 API Architecture (Revision 2 - post architecture review)

**Sprint:** AL-6
**Date:** 2026-12-19
**Status:** Approved with revisions applied
**Baseline:** 3235b01 (main) · Branch: feature/AL6-cloud-api-remote-execution
**Decisions:** ADR-004 (framework), ADR-005 (worker boundary & execution model)

---

## 1. Role Separation

The API is an orchestration and communication layer. It is not a build engine.

| Layer | Responsibility | Location |
|---|---|---|
| Cloud Build API | Request validation, lifecycle reporting, HTTP responses | cloud-build-api/src/main.py, models.py |
| Build Execution Adapter | Admission control, worker scheduling, result translation, retention | cloud-build-api/src/executor.py, state.py |
| AL-5 Worker (unchanged) | Materialization, Gradle execution, verification, error classification | cloud-build-worker/src/ |
| Workspace & artifacts | Scratch workspaces, per-build APK outputs | scratch_root / output_root |

FastAPI-specific code never enters the worker; the worker's build logic never
enters the API. The adapter is the only component that talks to both.

## 2. Integration Boundary (ADR-005)

The worker is invoked through its documented CLI, not imported:

    <python> cloud-build-worker/src/worker.py
        --input <input.json> --template-dir <t> --wrapper-dir <w>
        --scratch-root <s> --output-root <o>

- Result JSON is read from stdout and cross-checked against the exit code.
  A result claiming SUCCEEDED with a nonzero exit is reported as FAILED.
- No sys.path manipulation; no modification of AL-5 code or layout.
- Process isolation: a worker crash cannot take down the API process.
- The same CLI contract remains valid when the worker moves behind a
  Docker/network boundary in later sprints (DP: preserves options).

The adapter enforces an outer timeout (request timeout + 60s margin) as a
safety net; the worker's internal Gradle timeout remains the primary control
(AL-5 behavior preserved).

## 3. Build Lifecycle (honest, observable states)

    ACCEPTED → RUNNING → SUCCEEDED | FAILED

The AL-5 worker has internal stages (PREPARING, BUILDING, VERIFYING), but a
single CLI invocation does not expose them, and the API does not invent
progress it cannot observe. Internal worker stages map to external RUNNING.
Submissions rejected by validation or admission create no build record.

| State | Meaning | Set by |
|---|---|---|
| ACCEPTED | Validated, admitted, scheduled | API (submission) |
| RUNNING | Worker subprocess has started | Adapter |
| SUCCEEDED | Worker completed and verified the APK | Worker result |
| FAILED | Any failure path (build, verification, timeout, adapter) | Worker result / adapter |

## 4. Admission Control (bounded)

ThreadPoolExecutor bounds execution, not submission. Admission is explicit:

| Bound | Default (env) | Meaning |
|---|---|---|
| max_active | 1 (NOMAD_MAX_ACTIVE_BUILDS) | concurrently executing worker processes |
| max_in_flight | 4 (NOMAD_MAX_IN_FLIGHT_BUILDS) | accepted-but-not-terminal builds |

Exceeding in-flight capacity returns **503** with `Retry-After: 30` and
creates no build record. Capacity is released on every terminal outcome
(success, failure, timeout, adapter crash) via the adapter's `finally` block.

Default concurrency is 1: Android Gradle builds are memory- and CPU-heavy.
Increase only after measurement.

## 5. Cleanup & Retention

**clean_workspace** (AL-5, unchanged) removes only the scratch *source*
workspace. Verified artifacts in `output_root/<build_id>/` are never touched
by the worker; they are owned by the API's retention policy:

| Mechanism | Default | Effect |
|---|---|---|
| Artifact TTL | 3600s (NOMAD_ARTIFACT_TTL_SECONDS) | APK deleted; record marked `artifact_expired`; downloads → 410 |
| Record TTL | 86400s (NOMAD_RECORD_TTL_SECONDS) | terminal record evicted; status queries → 404 |
| Record cap | 500 | FIFO eviction of oldest terminal records |
| Startup sweep | always | orphaned scratch/output dirs from previous runs removed |

Artifacts are streamed via FileResponse; APKs are never fully loaded into API
memory. Records store summary metadata only — request file contents are never
retained after execution.

## 6. Security Posture (AL-6)

- Development binding: **127.0.0.1** by default; NOMAD_API_HOST is an explicit
  deployment decision.
- **No authentication** in AL-6 — documented limitation. Public exposure is
  release-blocking until authentication and TLS exist.
- All submitted projects are untrusted input: path traversal, absolute path,
  and drive-letter rejection; file count (500) and total size (10 MB) limits;
  timeout bounds.
- Responses never expose host paths: log_tail is sanitized to
  `<workspace>`/`<output>` and bounded to 4000 chars.
- Build isolation: each build uses its own scratch/output subdirectory keyed
  by build ID.
- Single-instance deployment assumption (shared scratch/output roots are not
  supported).

## 7. Environment Variables

| Variable | Default | Purpose |
|---|---|---|
| NOMAD_API_HOST | 127.0.0.1 | bind address (deployment decision) |
| NOMAD_API_PORT | 8000 | bind port |
| NOMAD_WORKER_PY | <repo>/cloud-build-worker/src/worker.py | worker CLI entry |
| NOMAD_WORKER_PYTHON | sys.executable | worker interpreter (python3 in container) |
| NOMAD_WORKER_TEMPLATE_DIR | <repo>/cloud-build-worker/templates/android | |
| NOMAD_WORKER_WRAPPER_DIR | <repo>/cloud-build-worker/templates/gradle_wrapper | |
| NOMAD_SCRATCH_ROOT | <temp>/nomad-builds | worker scratch workspaces |
| NOMAD_OUTPUT_ROOT | <temp>/nomad-outputs | APK outputs (API-owned retention) |
| NOMAD_MAX_ACTIVE_BUILDS | 1 | concurrent worker processes |
| NOMAD_MAX_IN_FLIGHT_BUILDS | 4 | bounded admission |
| NOMAD_ARTIFACT_TTL_SECONDS | 3600 | artifact retention |
| NOMAD_RECORD_TTL_SECONDS | 86400 | record retention |

## 8. Known Limitations (documented, accepted for AL-6)

- Build state and artifacts are not durable; restart loses both. The startup
  sweep makes this explicit rather than misleading.
- No cancellation: the AL-5 boundary provides no reliable process-kill, so the
  API does not advertise cancellation it cannot honor.
- Single instance; no horizontal scaling; no authentication / rate limiting.

## 9. Implementation Sequence (greedy increments)

1. **Done:** revised skeleton — imports, bounded admission, validation.
2. Unit tests for models, state, admission, adapter translation (no build).
3. Live smoke test: server + deliberately failing build (no local JDK) →
   honest FAILED path; artifact endpoint returns 409.
4. Docker e2e: real APK build, status polling, artifact download, SHA-256
   verification against X-SHA256 header.
5. Documentation closure + sprint report.

Each increment is independently testable and unblocks the next (greedy), and
none of them forecloses AL-7 persistence, worker relocation, or scaling (DP).
