# AL-5 Cloud Build Foundation — Engineering Handoff Report

**Sprint**: MS-AL5-CB-FOUNDATION (Phase AL)
**Author**: Build Infrastructure Workstream
**Audience**: Senior Engineering Review
**Branch**: `feature/AL5-cloud-build-foundation`
**Baseline Commit**: `369af5a80e8c7e9d51e1a7fb9f4f94e9d727eba9` (`369af5a`)
**Status**: COMPLETE — all milestones CB-01.1 through CB-01.5 verified

---

## 1. Executive Summary

This sprint delivered an independent, containerized Android APK build worker that
compiles generated source code into a verified debug APK without relying on any
local device resources (Termux), and — as a hard requirement — without modifying
a single line of the existing codebase.

The deliverable is a self-contained worker under `cloud-build-worker/`, packaged
as the Docker image `nomad-cloud-builder:al5`, communicating through a strict JSON
input/output contract, with full documentation under `docs/phases/phase-AL/AL5/`.

End state: a caller posts a build request (source files + metadata) and receives a
structured result containing the artifact path, size, and SHA-256 checksum — or a
classified, actionable error. The reference end-to-end execution completed in
46.54 seconds with a verified artifact.

---

## 2. Scope and Constraints

### 2.1 In Scope
- Reproducible Linux container build environment with pinned toolchain parity.
- Standalone worker: input validation, project materialization, Gradle execution,
  artifact discovery/verification, error classification, cleanup.
- Full documentation: baseline capture, infrastructure audit, reuse matrix,
  environment spec, I/O contract, ADRs.
- Automated verification: unit test suite + end-to-end build execution.

### 2.2 Hard Constraints (enforced and verified)
- **Zero modification** of `apps/`, `experiments/`, `packages/`. Verified in
  CB-01.5 via `git diff 369af5a -- apps experiments packages` → empty.
- Reusable logic from the existing Termux implementation had to be **copied and
  independently adapted** (never imported/coupled), with provenance logged in
  `REUSE_MATRIX.md`.
- All documentation centralized under `docs/phases/phase-AL/AL5/`.

### 2.3 Out of Scope (deferred to AL-6)
- Network-facing API/queue wrapper around the worker.
- Artifact persistence to object storage.
- Client/agent integration.

---

## 3. What Was Implemented

### 3.1 CB-01.1 / CB-01.2 — Baseline, Audit, Toolchain Discovery

Before writing any build code, we captured and audited the existing system:

- **`docs/phases/phase-AL/AL5/BASELINE.json`** — frozen record of the baseline
  commit, branch, and discovered toolchain versions.
- **`EXISTING_INFRASTRUCTURE_AUDIT.md`** — inventory of the existing Termux build
  agent, local build scripts, templates, and orchestration, identifying what
  exists, what is reusable, and what must remain untouched.
- **`REUSE_MATRIX.md`** — provenance log for every reused component:

| # | Source (existing) | Destination (new) | Mode |
|---|---|---|---|
| 1 | `apps/nomad_mobile/assets/gradle_wrapper/` | `cloud-build-worker/templates/gradle_wrapper/` | Direct reuse (copy) |
| 2 | Android project template @ `369af5a` | `cloud-build-worker/templates/android/` | Adapted to Kotlin DSL (AGP 8.7.3 / SDK 35) |
| 3 | `build_error_classifier.dart` | `cloud-build-worker/src/error_classifier.py` | Independent Python 3 port |
| 4 | Artifact verification + SHA-256 logic | `cloud-build-worker/src/verifier.py` | Independent Python 3 port |

**Established toolchain parity** (pinned, evidence-based):

| Component | Version |
|---|---|
| Base OS | Ubuntu 22.04 LTS (Jammy) via `eclipse-temurin:17-jdk-jammy` |
| JDK | 17 (Temurin) |
| Gradle | 9.1.0 (wrapper-pinned) |
| Android Gradle Plugin | 8.7.3 |
| Kotlin | 2.0.21 |
| compileSdk / targetSdk | 35 / 35 |
| minSdk | 24 |
| Build Tools | 35.0.0 |

### 3.2 CB-01.3 — Cloud Build Environment Container

- **`cloud-build-worker/Dockerfile`** producing image `nomad-cloud-builder:al5`:
  1. Base: `eclipse-temurin:17-jdk-jammy` (glibc required by `aapt2` — see §5.5).
  2. System deps: `unzip`, `wget`, `ca-certificates`, `python3`.
  3. Android command-line tools
     (`commandlinetools-linux-11076708_latest.zip`) + `sdkmanager` install of
     `platforms;android-35` and `build-tools;35.0.0`, with license acceptance.
  4. **Warm-up layer**: a minimal verification project
     (`test-projects/minimal/`) is built inside the image (`./gradlew --no-daemon
     assembleDebug`) so the Gradle distribution, AGP, and dependency caches are
     baked into the image layer. This is what brings per-build time down to
     under a minute.
  5. Worker payload layers: `templates/`, `src/`, `tests/`.

- **`docs/phases/phase-AL/AL5/BUILD_ENVIRONMENT.md`** — full environment
  specification and rebuild instructions.
- Verification: minimal project built in ~35s; artifact `app-debug.apk`
  (813,289 bytes, SHA-256
  `ecdb86afb71783ebe8404d07331b4301ab1695382d612f1e4ff649b3838f669d`).

### 3.3 CB-01.4 — Independent Cloud Build Worker

Implemented in **Python 3 standard library only** (ADR-003), with no runtime
dependencies beyond the container's Python installation:

| Module | Responsibility |
|---|---|
| `src/worker.py` | Orchestrator: payload validation → scratch workspace → build → verify → classify → cleanup → JSON result. CLI/self-test entry point. |
| `src/materializer.py` | Overlays Gradle wrapper + base Android template + caller-supplied files into an isolated project directory. Enforces relative-path-only writes and rejects path traversal. |
| `src/verifier.py` | Locates the produced APK, rejects missing/empty artifacts, computes SHA-256. |
| `src/error_classifier.py` | Maps Gradle output to categories: `JAVA`, `KOTLIN`, `MANIFEST`, `RESOURCE`, `UNKNOWN`. |

**Safety properties built in:**
- Scratch isolation per build: `/tmp/nomad-builds/{build_id}`; output per build:
  `/tmp/nomad-outputs/{build_id}`.
- Absolute paths and `..` traversal rejected at materialization time.
- Gradle executed with timeout enforcement and process-group termination
  (no orphaned daemons/processes on failure or timeout).
- Bounded log capture (`log_tail` in result) for diagnostics without unbounded
  memory use.
- Workspace cleanup after every run, success or failure.

**Supporting deliverables:**
- `tests/test_worker_unit.py` — 11 unit tests across classifier, materializer,
  verifier.
- `docs/phases/phase-AL/AL5/INPUT_OUTPUT_CONTRACT.md` — the formal JSON contract
  (request schema, response schema, error taxonomy).
- `docs/phases/phase-AL/AL5/decisions/ADR-001-worker-location.md`,
  `ADR-002-toolchain-pinning.md`, `ADR-003-worker-language.md`.

### 3.4 CB-01.5 — Verification and Sprint Report

- **Baseline integrity audit**: `git diff 369af5a -- apps experiments packages`
  → empty. PASS.
- **`docs/phases/phase-AL/AL5/SPRINT_REPORT.md`** — milestone matrix, toolchain
  spec, verification evidence, next-phase handoff.

---

## 4. How It Works (Execution Flow)

```text
Build Request (JSON via CLI/Stdin)
                │
                ▼
┌─────────────────────────────────────────────────────────────┐
│ Container: nomad-cloud-builder:al5                          │
│                                                             │
│   worker.py                                                 │
│   1. Validate payload schema + relative file paths          │
│   2. Create scratch dir /tmp/nomad-builds/{build_id}        │
│   3. materializer.py: overlay wrapper + template + inputs   │
│   4. Execute ./gradlew assembleDebug                        │
│      (timeout-bounded, process-group kill on expiry)        │
│   5. verifier.py: find APK → non-empty → SHA-256            │
│   6. error_classifier.py: categorize on failure             │
│   7. Cleanup scratch workspace                              │
└──────────────────────────┬──────────────────────────────────┘
                │
                ▼
Build Result (structured JSON)

```

Reference successful result:

```json
{
  "build_id": "cli-test-1797627993",
  "status": "SUCCEEDED",
  "duration_seconds": 46.54,
  "artifact": {
    "filename": "app-debug.apk",
    "size_bytes": 814045,
    "sha256": "d083f27bd49ad8006eb8e2ee98d598077362562a13a1599100b241736e952f43",
    "path": "/tmp/nomad-outputs/cli-test-1797627993/app-debug.apk"
  },
  "error": null,
  "error_category": null
}

```

---

## 5. Problems Encountered and How They Were Mitigated

### 5.1 Documentation Path Violation (process error, caught early)

* **Symptom:** `DirectoryNotFoundException` when scaffolding docs; initial target was `docs/AL5/`.
* **Root cause:** Repo convention is phase-scoped documentation (`docs/phases/phase-AL/AL5/`), which the initial scaffold step did not honor.
* **Mitigation:** Removed the misplaced tree, re-scaffolded under the correct path, and made the canonical docs root explicit in all subsequent blocks and in this report. No stray artifacts remain.

### 5.2 Automated Version Sweep Returned N/A for AGP/Kotlin/SDK

* **Symptom:** The initial regex-based sweep could not extract AGP, Kotlin, or SDK versions.
* **Root cause:** The project uses Kotlin DSL (`.kts`) formatting, and SDK values are indirected through Flutter variables (e.g., `flutter.compileSdkVersion`) plus template configuration files — patterns the naive regexes did not cover.
* **Mitigation:** Added a targeted inspection pass (Block 3.1) parsing `settings.gradle.kts` and the template configuration sources (`android_template.dart`, `android_template_config.dart`) directly. Toolchain parity was then pinned from this evidence and recorded in `BASELINE.json` / `BUILD_ENVIRONMENT.md` (ADR-002).

### 5.3 Docker Daemon Unavailable

* **Symptom:** Build failed with pipe connection error `//./pipe/dockerDesktopLinuxEngine`.
* **Root cause:** Docker Desktop was not running on the host.
* **Mitigation:** Started the Docker Desktop daemon and added a daemon availability preflight step before image builds in the execution procedure.

### 5.4 PowerShell Script Parser Breakage

* **Symptom:** Execution blocks intermittently failed to parse.
* **Root cause:** Markdown-style hyphens (`---`) and unquoted ampersands (`&`) inside comments/strings — invalid in PowerShell.
* **Mitigation:** Restructured the work into clean sub-blocks (5.1/5.2/5.3), standardized on `#` comments only, and banned unquoted `&` in all generated commands. No further parser failures after the convention was enforced.

### 5.5 `aapt2` libc Constraint (design-affecting)

* **Constraint:** `aapt2` (Android asset packaging) requires `glibc`; `musl`-based minimal images (e.g., Alpine) are not viable without shims.
* **Mitigation (by design):** Selected `eclipse-temurin:17-jdk-jammy` (Ubuntu 22.04, `glibc`) as the base image, accepting a larger image in exchange for toolchain correctness and JDK-17 parity with the existing project.

### 5.6 Minor: Git LF/CRLF Warnings

* **Symptom:** `LF will be replaced by CRLF` warnings on commit (Windows host).
* **Impact:** Cosmetic only; shell scripts executed inside the Linux container are sanitized at image build time (`sed -i 's/\r$//' gradlew`). No action required.

---

## 6. Verification Evidence

| Check | Result |
| --- | --- |
| Unit tests (in-container) | 11/11 PASS in 0.014s — classifier (5), materializer (3), verifier (3) |
| End-to-end build | SUCCEEDED in 46.54s |
| Artifact | `app-debug.apk`, 814,045 bytes, SHA-256 `d083f27b…e952f43` |
| Baseline integrity | `git diff 369af5a -- apps experiments packages` → empty |
| Gradle result | `BUILD SUCCESSFUL`, 33 actionable tasks executed |

---

## 7. Change Inventory

All changes are isolated to two new hierarchies:

```text
cloud-build-worker/           # Dockerfile, src/, templates/, tests/, test-projects/
docs/phases/phase-AL/AL5/     # audits, specs, contracts, ADRs, reports

```

Commit history on `feature/AL5-cloud-build-foundation`:

| Commit | Subject |
| --- | --- |
| `e7e082e` | AL-5 CB-01.1/01.2 infrastructure audit, reuse matrix, discovery findings |
| `d76fa45` | AL-5 CB-01.3 cloud build environment foundation |
| `51bfe96` | AL-5 CB-01.4: ADR-003, IO contract, provenance update |
| `ac8bbe1` | AL-5 CB-01.4: worker core, templates, unit tests, updated container |
| `75ed175` | AL-5 CB-01.4: contract and ADR-003 formatting |
| `(pending)` | AL-5 CB-01.5: final sprint completion report and sign-off |

---

## 8. Known Limitations / Notes for Reviewers

* Worker is currently invoked via CLI/self-test inside the container; no network interface by design (deferred to AL-6).
* Builds target debug APKs only; release signing is intentionally out of scope.
* Image size is non-trivial due to the `glibc` base + Android SDK; the warm-up layer trades image size for sub-minute builds. Multi-stage slimming is a possible future optimization.
* `UNKNOWN` error classification falls back to raw `log_tail`; the classifier taxonomy can be extended as real failure data accumulates.

---

## 9. Recommended Next Steps (Phase AL-6)

1. **Orchestration:** wrap the container in a queue consumer or HTTP runner (SQS/Redis/Celery or equivalent).
2. **Artifact persistence:** upload verified APKs from `/tmp/nomad-outputs/{build_id}/` to object storage (S3/GCS) with the SHA-256 recorded as object metadata.
3. **Agent integration:** wire the Nomad app / remote orchestrator to the worker via the validated `INPUT_OUTPUT_CONTRACT.md` — no contract changes anticipated.

**Sign-off:** Milestone `MS-AL5-CB-FOUNDATION` is complete, verified, and safe to merge pending code review. The existing local codebase is provably untouched.