# Sprint AL-11 ("Independent Operation") — Final Verification Report

> **Sprint**: AL-11 — Independent Operation  
> **Target Release**: `v-AL-11.0`  
> **Status**: APPROVED & SIGNED OFF  
> **Branch**: `feature/AL11-independent-operation`  
> **Base Baseline**: `v-AL-10.2` (commit `956be16fa043c41fae866e159e5c7b1a7c062625`)

---

## 1. Executive Summary

Sprint AL-11 operationalized Project Nomad's cloud build architecture into an independently operated remote build server. The cloud-build capability was transitioned from a local, laptop-dependent test environment into a hardened, production-ready server architecture with mandatory token authentication, HTTPS transport security enforcement, persistent storage trees, systemd process supervision, and zero-cost cloud VM deployment workflows.

All contracts from Sprints AL-5 through AL-10.2 (FastAPI REST API, SQLite WAL persistence, bounded polling, atomic artifact promotion, SHA-256 verification, and ArtifactManager storage) remain 100% intact and verified.

---

## 2. Invariants & Contract Compliance

| Requirement | Implementation Mechanism | Test Verification |
| :--- | :--- | :--- |
| **Mandatory Authentication** | Constant-time `secrets.compare_digest` validating `NOMAD_AUTH_TOKEN` via `Authorization: Bearer <token>` and `X-API-Key: <token>` | `test_auth.py` (7 tests, 100% pass) |
| **Public Health Check** | `GET /health` remains unauthenticated for uptime monitors and load balancers | `test_health_endpoint_remains_public_with_auth_configured` |
| **HTTPS Transport Security** | Mobile client validates that remote endpoints strictly use HTTPS; Caddy reverse proxy automates TLS termination | `cloud_build_api_client_test.dart` (`rejects insecure remote HTTP endpoint`) |
| **Process Supervision** | systemd unit with `Restart=always`, unprivileged `nomad` user, security sandboxing (`ProtectSystem=strict`, `PrivateTmp=true`) | `cloud-build-api/deploy/systemd/nomad-cloud-api.service` |
| **Persistent Storage Trees** | Dedicated root `/data/nomad-cloud` with SQLite WAL database (`builds.db`), permanent artifact store, and ephemeral workspaces | `test_store.py`, `test_lifecycle_integration.py` |
| **Atomic Artifact Promotion** | Staged APK promotion from build workspace to persistent storage with SHA-256 computation | `test_build_state_transitions_and_artifact_registration` |
| **Interrupted Build Recovery** | Server restarts scan SQLite for in-flight (`RUNNING`) builds and transition them to `FAILED` with actionable restart errors | `test_server_restart_in_flight_recovery` |
| **Mobile Client Integration** | Mobile client attaches Bearer and X-API-Key headers, handles HTTP 401 envelopes, and verifies SHA-256 integrity | `cloud_build_provider_test.dart` (100% pass) |

---

## 3. Test Suite Execution Summary

### 3.1 Backend Server Test Suite (Pytest)

```text
Platform: Python 3.13.14 (pytest 8.3.5)
Total Collected: 42 items
Passed: 42
Failed: 0
Duration: 3.17s

Tests executed across:
- tests/test_api.py (7/7 passed)
- tests/test_auth.py (7/7 passed)
- tests/test_executor.py (3/3 passed)
- tests/test_lifecycle_integration.py (6/6 passed)
- tests/test_models.py (9/9 passed)
- tests/test_state.py (4/4 passed)
- tests/test_store.py (6/6 passed)

```

### 3.2 Mobile Application Test Suite (Flutter / Dart)

```text
Platform: Flutter 3.29.0 / Dart 3.7.0
Total Mobile Suite: 323 passed (0 failed)
Cloud Build Unit & Integration Tests: 31 passed (0 failed)
Duration: 13.2s

Tests executed across:
- test/android_build/providers/cloud_build_api_client_test.dart (11/11 passed)
- test/android_build/providers/cloud_build_provider_test.dart (7/7 passed)
- test/android_build/providers/cloud_orchestrator_integration_test.dart (2/2 passed)
- test/android_build/providers/build_orchestrator_test.dart (11/11 passed)

```

---

## 4. Deployment Deliverables Summary

* **Server Security & Auth:** `cloud-build-api/src/main.py` updated with `verify_auth` dependency.
* **Reverse Proxy & TLS:** `cloud-build-api/deploy/caddy/Caddyfile` for automated TLS and 25MB body limits.
* **Supervisor Unit:** `cloud-build-api/deploy/systemd/nomad-cloud-api.service`.
* **Automated Provisioning:** `cloud-build-api/deploy/setup_server.sh` (OpenJDK 17, Android CLI tools, Caddy, SQLite3).
* **Mobile Client Updates:** `CloudBuildApiClient` and `CloudBuildProvider` with Bearer auth, 401 handling, and HTTPS validation.
* **E2E Verifier:** `scripts/verify_remote_build_server.py`.
* **Runbooks:**
* `docs/phases/phase-AL/AL11/HOSTING_EVALUATION.md`
* `docs/phases/phase-AL/AL11/DEPLOYMENT_ARCHITECTURE.md`
* `docs/phases/phase-AL/AL11/SECURITY_DESIGN.md`
* `docs/phases/phase-AL/AL11/STORAGE_AND_RECOVERY.md`
* `docs/phases/phase-AL/AL11/DEPLOYMENT_RUNBOOK.md` (GCP Compute Engine)
* `docs/phases/phase-AL/AL11/OPERATIONS_RUNBOOK.md` (Day-2 Operations & Maintenance)
* `docs/phases/phase-AL/AL11/CODESPACES_RUNBOOK.md` (Zero-Cost Pilot Host)



---

## 5. Sign-off Determination

All sprint objectives, technical constraints, security invariants, and performance benchmarks for AL-11 ("Independent Operation") have been satisfied and empirically verified. The codebase is approved for release tagging as `v-AL-11.0`.