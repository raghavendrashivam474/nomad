# Sprint Completion Report — AL-7: Artifact Delivery & Lifecycle Management
**Sprint:** AL-7 (Phase AL — Cloud Build System)  
**Branch:** `feature/AL7-artifact-delivery-lifecycle`  
**Baseline Commit:** Tag `v-AL-6` (`617887a`)  
**Status:** COMPLETE — ALL ACCEPTANCE CRITERIA & INTEGRITY GATES PASSED

---

## 1. Executive Summary

The AL-7 sprint delivered durable artifact persistence, crash recovery, and deterministic lifecycle management for the Nomad Cloud Build API subsystem (`cloud-build-api`). 

### Core Architectural Accomplishments:
- **Zero-Dependency SQLite Persistence Engine (ADR-006)**: Implemented standard library `sqlite3` persistence with WAL mode (`PRAGMA journal_mode = WAL;`), foreign key cascades, and thread-safe connection leasing. Builds and artifacts survive complete server process termination.
- **Durable Artifact Decoupling (ADR-006)**: Artifacts are atomically promoted from temporary compilation output staging to `workspaces/artifacts/<build_id>/<filename>`, isolating durable binaries from ephemeral workspace purges.
- **4-State Deterministic Lifecycle Machine (ADR-007)**: Strict lifecycle states (`AVAILABLE`, `EXPIRED`, `MISSING`, `DELETED`) mapped to explicit HTTP status codes (`200 OK`, `410 Gone`, `404 Not Found`, `409 Conflict`).
- **Crash & Restart Recovery (ADR-007)**: In-flight builds interrupted by a restart are deterministically marked as `FAILED` with error category `SERVER_RESTARTED`. Ephemeral scratch and outputs are swept on boot without affecting durable artifacts.
- **Retention Janitor Daemon**: Background maintenance thread enforces TTL expiration, scrubs expired artifact files from disk, and removes orphaned build directories.
- **Cross-Platform Verification & CI Fix**: Resolved the Flutter mobile analyzer unused import warning in `apps/nomad_mobile` and hardened cross-platform path validation in `cloud-build-worker`.

---

## 2. Architecture Review Gates Verification Matrix

| Gate | Description | Status | Evidence / Verification Method |
| :---: | :--- | :---: | :--- |
| **G1** | Zero External Infrastructure | ✅ **PASSED** | Uses standard library `sqlite3` exclusively; no Redis, PostgreSQL, MySQL, Celery, or external object stores. |
| **G2** | WAL-Mode SQLite Persistence | ✅ **PASSED** | Database initialized with `PRAGMA journal_mode = WAL;` and `PRAGMA busy_timeout = 5000;`. Concurrent readers and writers operate without contention. |
| **G3** | Atomic Artifact Promotion | ✅ **PASSED** | Worker artifacts staged and promoted to `workspaces/artifacts/<build_id>/` with pre- and post-promotion SHA-256 integrity verification. |
| **G4** | Restart & Crash Recovery | ✅ **PASSED** | On server boot, `executor.startup_recovery()` recovers interrupted in-flight builds to `FAILED` (`SERVER_RESTARTED`), reconciles disk presence, and prunes expired records. Verified in `test_server_restart_in_flight_recovery`. |
| **G5** | Deterministic HTTP Lifecycle | ✅ **PASSED** | Polling and download endpoints return `200` for `AVAILABLE`, `410` for `EXPIRED`, `404` for `MISSING`, and `409` for in-flight/failed builds with structured JSON envelopes. |
| **G6** | Zero Regression on AL-5 / AL-6 | ✅ **PASSED** | All 11 `cloud-build-worker` tests, all 35 `cloud-build-api` tests, and all Flutter mobile/core tests pass green. |

---

## 3. Acceptance Criteria Verification

| Requirement | Status | Evidence / Verification Details |
| :--- | :---: | :--- |
| **AC-1: SQLite WAL Persistence** | ✅ Verified | `src/store.py` defines `builds` and `artifacts` tables with indexing, transactional write-through caching, and connection pooling. |
| **AC-2: Durable Artifact Storage** | ✅ Verified | Artifacts stored under `workspaces/artifacts/<build_id>/<filename>`. Validated across full server restarts. |
| **AC-3: Cryptographic Verification** | ✅ Verified | SHA-256 digest calculated and verified during promotion; returned in `X-Checksum-SHA256` HTTP headers. |
| **AC-4: Honest Lifecycle States** | ✅ Verified | `AVAILABLE` (200), `EXPIRED` (410), `MISSING` (404), `BUILD_NOT_SUCCEEDED` (409). |
| **AC-5: Startup Reconciliation** | ✅ Verified | `executor.startup_recovery()` sweeps orphaned scratch workspaces while protecting durable artifacts. |
| **AC-6: Mobile CI Compliance** | ✅ Verified | Unused `import 'dart:async';` removed from `companion_and_orchestrator_integration_test.dart`; `flutter analyze` returns 0 issues. |

---

## 4. Test Verification Summary

### 4.1 Cloud Build API (`cloud-build-api/tests/`)
- **Total Tests**: 35 passed (0 failed, 0 errors).
- **Test Categories**:
  - `test_models.py` (9 tests): Schema validation, path traversal rejections, parameter bounds.
  - `test_state.py` (4 tests): Admission control, capacity bounds, FIFO eviction, state machine transitions.
  - `test_store.py` (7 tests): SQLite WAL mode, crash recovery, interrupted build recovery, queries.
  - `test_executor.py` (3 tests): Subprocess invocation, mock compile failures, corrupt output handling.
  - `test_api.py` (6 tests): Endpoints, health checks, error envelopes, lifecycle downloads.
  - `test_lifecycle_integration.py` (6 tests): End-to-end restart persistence, in-flight recovery, missing disk reconciliation, TTL expiration, janitor sweeps, corrupt artifact detection.

### 4.2 Cloud Build Worker (`cloud-build-worker/tests/`)
- **Total Tests**: 11 passed (0 failed).
- **Categories**: Error classification, materialization security, verification and hashing.

### 4.3 Flutter App & Nomad Core
- `flutter analyze packages/nomad_core` $\rightarrow$ 0 issues.
- `flutter test packages/nomad_core` $\rightarrow$ 20/20 passed.
- `flutter analyze apps/nomad_mobile` $\rightarrow$ 0 issues.
- `flutter test apps/nomad_mobile` $\rightarrow$ 282/282 passed.
