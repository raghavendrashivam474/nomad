# AL-6 Baseline — Cloud API & Remote Execution

**Sprint:** AL-6  
**Date:** 2026-12-19  
**Baseline Commit:** 3235b01  
**Baseline Tag:** v-AL-5 (points to e4290f4, ancestor of 3235b01)  
**Branch:** feature/AL6-cloud-api-remote-execution

---

## 1. Repository State Verification

### Git State
- **Current Branch:** main (at time of baseline)
- **Working Tree:** Clean
- **Sync Status:** 0 ahead, 0 behind origin/main

### Baseline Commit
- **Commit Hash:** 3235b01414b6e334ac7b7de5fbf55a77b8a74823
- **Commit Message:** Merge branch 'feature/AL5-cloud-build-foundation' into main (v-AL-5: Cloud Build Foundation)
- **Merge Parents:** 369af5a (previous main), e4290f4 (AL-5 feature tip)

### Tag Verification
- **Tag:** v-AL-5
- **Points To:** e4290f4b14e039d78d92ad3057eb50865891aabe
- **Relationship to 3235b01:** e4290f4 is the second parent (feature branch tip) of the merge commit 3235b01
- **Tree Comparison:** IDENTICAL — v-AL-5 and 3235b01 have the same content

### Discrepancy Resolution
The AL-5 handoff listed "Commit: 3235b01, Tag: v-AL-5" as if they were a single reference. Investigation revealed:
- v-AL-5 tag points to e4290f4 (the last commit on the AL-5 feature branch)
- 3235b01 is the merge commit that brought that branch into main
- Both represent the same AL-5 state; the handoff conflated two different reference types
- **Resolution:** Use 3235b01 (main branch HEAD) as the canonical baseline for AL-6

## 2. Existing Worker Structure

### Directory Layout
```text
cloud-build-worker/
├── src/
│   ├── worker.py (135 lines) — Main orchestration
│   ├── materializer.py (91 lines) — Project materialization
│   ├── verifier.py (36 lines) — APK verification & SHA-256
│   └── error_classifier.py (31 lines) — Build error categorization
├── tests/
│   └── test_worker_unit.py (59 lines) — Unit tests
├── templates/
│   ├── android/ — Android project template
│   └── gradle_wrapper/ — Gradle wrapper files
├── test-projects/
│   └── minimal/ — Minimal test project for e2e
├── Dockerfile (39 lines) — Container definition
├── README.md — Worker documentation
└── scripts/ — (empty, not in brief)
```

### Key Files
| File | Purpose | Lines |
|------|---------|-------|
| `src/worker.py` | Main orchestration, `execute_build()` function | 135 |
| `src/materializer.py` | `safe_relpath()`, `materialize_project()` | 91 |
| `src/verifier.py` | `find_debug_apk()`, `verify_and_hash_apk()` | 36 |
| `src/error_classifier.py` | `classify_build_error()`, `BuildErrorCategory` | 31 |
| `tests/test_worker_unit.py` | Unit tests for all modules | 59 |
| `Dockerfile` | Container with JDK 17, Android SDK 35, Gradle 9.1.0 | 39 |

---

## 3. Worker Invocation Method

### Primary Entry Point
The worker exposes a **callable Python function**:

```python
def execute_build(
    input_data: Dict[str, Any],
    template_dir: str,
    wrapper_dir: str,
    scratch_root: str,
    output_root: str
) -> Dict[str, Any]:
```

### CLI Interface
The worker also has a CLI wrapper (`main()` function) that:

- Accepts `--input <path>` for JSON input file
- Accepts `--template-dir`, `--wrapper-dir`, `--scratch-root`, `--output-root` for path overrides
- Calls `execute_build()` with the parsed arguments
- Prints JSON result to stdout
- Exits `0` on `SUCCEEDED`, `1` on `FAILED`

### Input Format (from `INPUT_OUTPUT_CONTRACT.md`)
```json
{
  "build_id": "req-20250101-001",
  "project_name": "SampleApp",
  "package_name": "com.nomad.sampleapp",
  "version_code": 1,
  "version_name": "1.0.0",
  "files": {
    "java/com/nomad/sampleapp/MainActivity.kt": "package com.nomad.sampleapp\n..."
  },
  "timeout_seconds": 300,
  "clean_workspace": true
}
```

### Output Format
```json
{
  "build_id": "req-20250101-001",
  "status": "SUCCEEDED",
  "duration_seconds": 32.4,
  "artifact": {
    "filename": "app-debug.apk",
    "size_bytes": 813289,
    "sha256": "ecdb86afb71783ebe8404d07331b4301ab1695382d612f1e4ff649b3838f669d",
    "path": "/tmp/nomad-outputs/req-20250101-001/app-debug.apk"
  },
  "error": null,
  "error_category": null,
  "log_tail": "... Gradle build output ..."
}
```

## 4. Build Lifecycle States
The worker tracks status internally:

```text
QUEUED → PREPARING → BUILDING → VERIFYING → SUCCEEDED / FAILED
```

The `execute_build()` function updates `result["status"]` as it progresses through these states.

## 5. Artifact Lifecycle
- **Materialization:** Project files written to `{scratch_root}/{build_id}/`
- **Build:** Gradle runs in workspace, produces APK in `app/build/outputs/apk/debug/`
- **Verification:** APK copied to `{output_root}/{build_id}/`, verified, SHA-256 computed
- **Cleanup:** If `clean_workspace=true`, workspace deleted after build
- **Output Directory:** `{output_root}/{build_id}/app-debug.apk`
- **Artifact Metadata:** Includes `path`, `sha256`, `size_bytes`, `filename`

## 6. Existing Test Results
### Unit Tests (`pytest`)
- **Total:** 11 tests
- **Passed:** 10
- **Failed:** 1
- **Failed Test:** `test_absolute_path_rejection`
- **File:** `tests/test_worker_unit.py:39`
- **Error:** `AssertionError: MaterializationError not raised`
- **Root Cause:** Platform-specific path handling. On Windows, `/etc/passwd` is not an absolute path (needs `C:\` prefix). Test likely passes in Docker (Linux) but fails on Windows host.
- **Impact:** Does not affect worker functionality — this is a test portability issue
- **Action:** Document as pre-existing AL-5 issue; verify in Docker during e2e test
- **Error Classifier Tests:** PASSED (5/5)
- **Materializer Tests:** PASSED (2/3) — one platform-specific failure
- **Verifier Tests:** PASSED (3/3)

## 7. Existing Limitations
- **No HTTP API:** Worker is invoked via CLI or direct function call only
- **No Concurrency Control:** No limit on simultaneous builds
- **No Build Persistence:** Build state lost on process restart
- **No Artifact Retention Policy:** Artifacts remain in output directory indefinitely
- **Platform-Specific Test:** One test fails on Windows due to path assumptions
- **No Authentication:** No access control on build submission

## 8. Proposed API Integration Boundary
### Architecture
```text
HTTP API (FastAPI) → ThreadPoolExecutor → execute_build() → Gradle
```

### Key Decisions
- **In-Process Execution:** Call `execute_build()` directly, not as subprocess
- **Thread Pool:** Use `concurrent.futures.ThreadPoolExecutor` for background builds
- **No External Queue:** In-memory job tracking sufficient for single-instance AL-6
- **Lifecycle Mapping:** Expose worker's internal states (`PREPARING`/`BUILDING`/`VERIFYING`) via API

### Rationale
- Worker is already a clean function boundary (no POSIX-specific calls)
- No need for Redis/Celery/RabbitMQ for initial single-instance deployment
- Builds take 30-60 seconds; thread pool handles this without blocking HTTP
- Simpler to test and debug than distributed architecture

### Trade-offs Accepted
- Build state lost on API restart (acceptable for AL-6, documented in `SECURITY_AND_FAILURE_HANDLING.md`)
- Single-instance only (horizontal scaling deferred to AL-7+)
- No build history persistence (in-memory only)

## 9. Environment
### Local Development
- **OS:** Windows 10/11
- **Python:** 3.13.14
- **pytest:** 8.3.5
- **Docker:** 29.5.3 (daemon may need to be started)

### Container
- **Base Image:** `eclipse-temurin:17-jdk-jammy`
- **Android SDK:** Platform 35, Build Tools 35.0.0
- **Gradle:** 9.1.0 (via wrapper)
- **AGP:** 8.7.3
- **Kotlin:** 2.0.21

## 10. Next Steps
1. Write `SPRINT_PLAN.md`
2. Design API contract (`API_CONTRACT.md`)
3. Implement API layer (new code, no worker modifications)
4. Write API tests
5. End-to-end test with Docker build

Baseline established per AL-6 brief Section 13 Step 1.
Post-review revision (2026-12-19): Section 8's proposed in-process import
boundary was revised after the AL-6 architecture review. The worker is now
invoked through its documented CLI (subprocess). See
decisions/ADR-005-execution-model.md.
