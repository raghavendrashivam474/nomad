# AL-11 Deployment Architecture Specification

> **Sprint**: AL-11 — Independent Operation  
> **Status**: APPROVED  
> **Topology**: Single-Host Remote Linux Server with Process Supervision & Reverse Proxy

---

## 1. High-Level Architecture Topology

```text
         NOMAD MOBILE (Android Device / WAN)
                       |
                       | HTTPS (Port 443 / TLS 1.3)
                       | Authorization: Bearer <NOMAD_AUTH_TOKEN>
                       v
        REVERSE PROXY (Caddy Server)
         - Automatic TLS Certificate via Let's Encrypt / ZeroSSL
         - Request body size limit: 25 MB
         - Security headers (HSTS, No-Sniff, X-Frame-Options)
         - Reverse proxy to 127.0.0.1:8000
                       |
                       | HTTP (Local Loopback)
                       v
     FASTAPI CLOUD BUILD API (AL-6/AL-7 / Port 8000)
         - Process Supervisor: systemd (nomad-cloud-api.service)
         - Bounded Admission: MAX_ACTIVE_WORKERS=1, MAX_IN_FLIGHT=4
         - Synchronous SQLite WAL Write-Through
                       |
                       | Subprocess CLI Boundary (start_new_session=True)
                       v
      CLOUD BUILD WORKER (AL-5 / worker.py)
         - Ephemeral Scratch: /tmp/nomad-builds/<build_id>/
         - OpenJDK 17 + Android SDK 34 (Command-line Tools)
         - Subprocess: ./gradlew --no-daemon assembleDebug
                       |
                       v
         ATOMIC ARTIFACT PROMOTION (AL-7)
         - Verify APK size > 0 and compute SHA-256
         - Move to /data/nomad-cloud/artifacts/<build_id>/app-debug.apk
         - Record in /data/nomad-cloud/database/nomad_builds.db (WAL)
                       |
                       | Secure Streaming with X-Checksum-SHA256 Header
                       v
         NOMAD MOBILE (ArtifactManager Storage)

```

---

## 2. Component Responsibility Matrix

| Component | Responsibility | Failure Domain & Recovery |
| --- | --- | --- |
| **Caddy** | Ingress TLS termination, request limits, HTTP→HTTPS redirect | Auto-restarted by `systemd`; TLS certs auto-renewed |
| **Cloud Build API** | Admission control, authentication, status tracking, artifact streaming | Supervised by `systemd`; restores DB on boot |
| **SQLite DB** | WAL-mode metadata store for builds and artifact records | ACID compliant; survives process and OS reboots |
| **Worker Subprocess** | Project materialization, Gradle compilation, APK verification | Isolated in separate process tree; killed on timeout |
| **Janitor Thread** | Prunes expired physical artifacts and records per TTL | In-process daemon thread running periodic sweep |

---

## 3. Directory & Mount Separation

```text
/opt/nomad/
├── cloud-build-api/          # API Application Source
├── cloud-build-worker/       # Worker & Gradle Templates
└── venv/                     # Python 3 Virtual Environment

/data/nomad-cloud/            # PERSISTENT STORAGE ROOT (Durable Disk Mount)
├── database/
│   ├── nomad_builds.db       # SQLite Metadata Store
│   ├── nomad_builds.db-wal
│   └── nomad_builds.db-shm
└── artifacts/
    └── <build_id>/
        └── app-debug.apk     # Durable Harvested Binaries

/tmp/                         # EPHEMERAL SCRATCH ROOT (Wiped on reboot)
├── nomad-builds/             # Isolated build workspaces
└── nomad-outputs/            # Temporary worker staging directories

```