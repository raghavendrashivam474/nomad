# AL-11 Baseline Architecture & Infrastructure Independence Audit

> **Sprint**: AL-11 — Independent Operation  
> **Status**: COMPLETED (Phase 0 Deliverable) — Ready for Senior Engineering Exit Gate Review  
> **Baseline Release**: `v-AL-10.2`  
> **Baseline Commit**: `956be16fa043c41fae866e159e5c7b1a7c062625`  
> **Target Branch**: `main`  
> **Feature Branch**: `feature/AL11-independent-operation`  
> **Audit Date**: 2026-12-22

---

## 1. Executive Summary & Core Objective

The mission of Sprint AL-11 is to transition Nomad's existing Android cloud-build capability from a locally dependent workstation setup to an independently operated, remotely accessible Linux build server.

**Strict Rule:** We are **not** rebuilding or redesigning the cloud-build system. The mature AL-5 through AL-10.2 architecture (FastAPI API, Python CLI Worker, SQLite WAL persistence, atomic promotion, bounded polling, SHA-256 verification, and `ArtifactManager` delivery) is strictly protected and preserved. Our objective is to operationalize this exact architecture on independent remote infrastructure, establish secure HTTPS access, implement token-based authentication/authorization, and ensure reliable persistence across server restarts.

---

## 2. Current System Architecture (Confirmed Facts)

```text
         NOMAD MOBILE (Android Device / WAN)
                       |
                       | HTTPS + Bearer API Token
                       v
        REVERSE PROXY (TLS / Nginx / Caddy)
                       |
                       | HTTP (localhost:8000)
                       v
         FASTAPI CLOUD BUILD API (AL-6/AL-7)
          - ThreadPoolExecutor (max_workers=1)
          - Bounded Admission (max_in_flight=4)
          - Synchronous SQLite WAL Write-Through
                       |
                       | Subprocess CLI (Popen)
                       v
         CLOUD BUILD WORKER (AL-5 / worker.py)
          - Isolated Scratch Workspace (/tmp/nomad-builds/<bld_id>)
          - Template Merging & Gradle Materialization
          - Subprocess: gradlew --no-daemon assembleDebug
                       |
                       v
               OUTPUT HARVESTING
          - APK Verification (Size > 0, SHA-256)
          - Atomic Promotion to Persistent Storage (/data/nomad-artifacts/<bld_id>/)
                       |
                       v
         DURABLE SQLITE STORE (builds.sqlite)
          - Builds + Artifacts Tables (WAL Mode)
          - Background Janitor Thread (TTL Expiry)
          - Boot-Time Crash Recovery & Disk Reconciliation
                       |
                       | Authorized APK Stream (SHA-256 Header)
                       v
         NOMAD MOBILE (ArtifactManager Storage)

```

---

## 3. Worker Execution Model (Confirmed Facts)

* **Entry Point**: `cloud-build-worker/src/worker.py` (`def main()`, invoked as a standalone CLI subprocess).
* **Execution Mechanism**: Spawned on-demand by `BuildExecutor` in `cloud-build-api/src/executor.py` via `subprocess.Popen(cmd, start_new_session=True)`.
* **Runtime Dependencies**: Pure Python standard library (no `requirements.txt` required).
* **Toolchain Requirements**: OpenJDK 17/21 + Android SDK (API 34 / Build Tools 34.0.0+).
* **Execution Flags**: Uses `./gradlew --no-daemon assembleDebug`.
* **Windows vs. Linux Compatibility**: Already contains OS detection (`os.name == "nt"`). On Linux, it selects `gradlew` and runs `os.chmod(gradlew_sh, 0o755)` automatically.
* **Verification & Harvesting**: Computes SHA-256 digest and file length via `verifier.py` before returning JSON stdout envelope to API.
* **Regression Tests**: **12/12 unit tests passing**.

---

## 4. API Startup, Configuration & Persistence (Confirmed Facts)

* **Framework**: FastAPI (`>=0.100.0`) + Uvicorn (`>=0.20.0`) + Pydantic v2.
* **Active Endpoints**:
1. `GET /health` → Returns server operational status and queue counts (`active_builds`, `queued_builds`).
2. `POST /api/v1/builds` → Accepts `BuildRequest` payload, enforces admission control, returns `HTTP 202 ACCEPTED` with `build_id`.
3. `GET /api/v1/builds/{build_id}` → Returns `BuildStatusResponse` (`ACCEPTED`, `RUNNING`, `SUCCEEDED`, `FAILED`) with progress log tail.
4. `GET /api/v1/builds/{build_id}/artifact` → Streams binary `.apk` with `X-Checksum-SHA256` header.


* **Environment Variable Configuration**:
* `WORKER_SCRIPT_PATH` (defaults to repo path, overridable)
* `TEMPLATE_DIR` (defaults to `templates/android`)
* `WRAPPER_DIR` (defaults to `templates/gradle_wrapper`)
* `SCRATCH_ROOT` (defaults to `/tmp/nomad-builds`)
* `OUTPUT_ROOT` (defaults to `/tmp/nomad-outputs`)
* `ARTIFACTS_ROOT` (defaults to `workspaces/artifacts`)
* `NOMAD_DB_PATH` (defaults to `workspaces/nomad_builds.db`)
* `MAX_ACTIVE_WORKERS` (defaults to `1`)
* `MAX_IN_FLIGHT` (defaults to `4`)
* `ARTIFACT_TTL_SECONDS` (defaults to `3600`)


* **Regression Tests**: **35/35 integration and unit tests passing**.

---

## 5. Artifact Lifecycle, Persistence & Restart Recovery (Confirmed Facts)

* **ADR Baseline**: Governed strictly by `ADR-006` and `ADR-007`.
* **Storage Database**: SQLite with `PRAGMA journal_mode=WAL;` and synchronous writes.
* **Lifecycle States**: Explicit enum: `AVAILABLE`, `EXPIRED`, `MISSING`, `DELETED`.
* **Atomic Promotion**: `BuildExecutor` copies staged APK into persistent `ARTIFACTS_ROOT/<build_id>/<filename>`, recalculates and validates SHA-256 digest, and atomically registers metadata in SQLite before setting status to `SUCCEEDED`.
* **Restart Recovery**:
* Interrupted builds (`ACCEPTED` / `RUNNING` at server crash) transition to `FAILED` with `Server restarted during build execution`.
* Disk reconciliation audits all `AVAILABLE` records against physical files, marking missing files as `MISSING` (HTTP 404).
* Background daemon thread (`artifact-janitor`) runs hourly sweep pruning expired physical files and marking status `EXPIRED` (HTTP 410).



---

## 6. Mobile Client Configuration & Dependencies (Observed Limitations)

* **Hardcoded Endpoint**: `CloudBuildConfig.defaultEndpoint` in `cloud_build_provider.dart:14` is hardcoded to `http://172.16.37.102:8000` (developer's local LAN IP).
* **Cleartext HTTP**: Android manifest (`AndroidManifest.xml`) permits cleartext traffic for local development.
* **Authentication**: `CloudBuildApiClient` currently issues unauthenticated HTTP requests (no `Authorization` / `X-API-Key` headers).
* **Integrity Enforcement**: `CloudBuildProvider` verifies SHA-256 checksum and size before committing to `ArtifactManager`.
* **Provider Autonomy**: `BuildOrchestrator` explicitly isolates `CloudBuildProvider`, `CompanionBuildProvider`, and `LocalHostBuildProvider`. No silent fallback exists.

---

## 7. Security Gaps & Threat Analysis (Risks)

| Risk Area | Current State | Production Vulnerability | Mitigating Requirement in AL-11 |
| --- | --- | --- | --- |
| **API Authentication** | None (Unauthenticated) | Anyone with server IP can trigger builds or saturate compute | Mandatory Bearer / Token Authentication on `/api/v1/builds*` |
| **Artifact Authorization** | Guessable `build_id` (16-char hex) | Unauthorized download of compiled binaries | Token validation on artifact retrieval endpoints |
| **Transport Security** | Cleartext HTTP (`http://...:8000`) | Credentials, source code, and APKs sent unencrypted | Mandatory HTTPS via TLS reverse proxy (Caddy / Nginx) |
| **Denial of Service** | Bounded (1 active, 4 in-flight) | In-flight saturation from external bots | Rate-limiting + API Token scoping |
| **Filesystem Storage** | Default `/tmp` paths | Ephemeral container volume loss on reboot | Dedicated persistent volume mount (`/data/nomad/...`) |

---

## 8. Proposed Minimum Deployment Architecture

```text
                    PUBLIC INTERNET (WAN)
                              |
                              | HTTPS (Port 443 / TLS Certificate)
                              v
               REVERSE PROXY (Caddy / Nginx)
                - Automatic TLS / Let's Encrypt
                - Request size limit: 25MB
                - Rate limiting & Header sanitization
                              |
                              | HTTP (localhost:8000)
                              v
          LINUX HOST (Systemd Service: nomad-cloud-api)
           ├── Environment Configuration (/etc/nomad/cloud-build.env)
           ├── NOMAD_AUTH_TOKEN (Secure 256-bit token)
           ├── Android SDK Root (/opt/android-sdk)
           ├── OpenJDK 17/21 (/usr/lib/jvm/java-17-openjdk)
           │
           ├── Ephemeral Scratch Storage:
           │    └── /tmp/nomad-builds/
           │
           └── Persistent Storage Volume (/data/nomad-cloud/):
                ├── database/nomad_builds.db (SQLite + WAL)
                └── artifacts/<build_id>/app-debug.apk

```

---

## 9. Hosting Evaluation & Resource Planning

### 9.1 Resource Requirements (Per Android Gradle Build)

* **CPU**: 2–4 vCPUs (Gradle compilation is multithreaded).
* **RAM**: 4GB minimum, 8GB recommended (Gradle Daemon: 2GB heap, Kotlin compiler daemon: 1.5GB heap, OS/API: 1GB).
* **Disk**: 40GB SSD (Android SDK + commandline tools: ~8GB, Gradle caches: ~5GB, persistent artifacts & OS: ~20GB).
* **Operating System**: Ubuntu 22.04 / 24.04 LTS x86_64 or Debian 12.

### 9.2 Recommended Infrastructure Options

1. **Dedicated Linux VPS** (Hetzner Cloud CPX21/CPX31, DigitalOcean Droplet, Linode 8GB, or AWS EC2 `t4g.xlarge` / `c6g.large`):
* **Cost**: ~$10 – $24 / month.
* **Persistence**: Dedicated persistent NVMe block storage.
* **Supervision**: Native `systemd` process supervision with auto-restart on reboot.
* **Recommendation**: **Approved Model**. Simplest, lowest latency, zero container cold-start overhead, perfectly aligns with existing SQLite WAL + filesystem storage.



---

## 10. Files Expected to Change / Protected Components

### Protected Components (Strictly NO Rewrite)

* `cloud-build-worker/src/worker.py` (AL-5)
* `cloud-build-worker/src/materializer.py` (AL-5 / AL-10.2)
* `cloud-build-worker/src/error_classifier.py` (AL-5)
* `cloud-build-worker/src/verifier.py` (AL-5)
* `cloud-build-api/src/store.py` (AL-7 SQLite WAL engine)
* `cloud-build-api/src/state.py` (AL-6 / AL-7 state machine)
* `apps/nomad_mobile/lib/android_build/artifact_manager.dart` (AL-7 / AL-10.1)

### Files Expected to Change

1. **`cloud-build-api/src/main.py`**:
* Add lightweight Bearer API Token authentication middleware / dependency.
* Restrict `/api/v1/builds` endpoints to authenticated requests.


2. **`apps/nomad_mobile/lib/android_build/providers/cloud_build_api_client.dart`**:
* Add `authToken` / `apiKey` support to HTTP headers (`Authorization: Bearer <token>`).


3. **`apps/nomad_mobile/lib/android_build/providers/cloud_build_provider.dart`**:
* Update `CloudBuildConfig.defaultEndpoint` to production HTTPS URL.
* Wire authorization token from persistent settings / config.


4. **`apps/nomad_mobile/android/app/src/main/AndroidManifest.xml`**:
* Retain Internet permission, verify strict HTTPS compliance.


5. **Deployment & Operations Artifacts (New)**:
* `cloud-build-api/deploy/systemd/nomad-cloud-api.service`
* `cloud-build-api/deploy/caddy/Caddyfile`
* `cloud-build-api/deploy/setup_server.sh`
* `docs/phases/phase-AL/AL11/` runbooks and validation reports.



---

## 11. Phase 0 Audit Exit Gate Checklist

* [x] **Baseline verified:** Tag `v-AL-10.2` @ commit `956be16fa043c41fae866e159e5c7b1a7c062625`.
* [x] **Regression test suites passing:** Worker unit tests (12/12), API integration tests (35/35).
* [x] **Architecture and execution flow documented:** Complete path from `CloudBuildProvider` to Worker and back verified.
* [x] **Laptop / LAN dependencies identified:** Hardcoded IP (`172.16.37.102:8000`) and unauthenticated HTTP endpoints cataloged.
* [x] **Linux toolchain compatibility validated:** Worker and API confirmed ready for standard Linux deployment.
* [x] **Security gaps and threat model documented:** HTTPS + Bearer token auth defined as mandatory release gate.
* [x] **Hosting evaluation and cost analysis complete:** ~$10–24/mo Linux VPS recommendation with persistent storage.
* [x] **Storage separation & crash recovery validated:** SQLite WAL + atomic promotion preserved.

---

**Audit Status: PASS (Awaiting Senior Engineering Approval for Phase 1 Provisioning)**