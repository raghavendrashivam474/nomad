# AL-7 Architecture Document: Artifact Delivery & Lifecycle Management
**Phase:** Phase AL (Cloud Build System)  
**Sprint:** AL-7  
**Status:** Approved & Implemented  
**Decisions Enforced:** ADR-006 (SQLite WAL Storage), ADR-007 (Lifecycle & Restart Recovery)

---

## 1. Executive Overview

Nomad AL-7 upgrades the Cloud Build API subsystem (`cloud-build-api`) from in-memory ephemeral record tracking into a **durable, crash-consistent, restart-resilient build persistence and artifact lifecycle engine**.

AL-7 addresses the key limitations of AL-6:
1. **Server Restart Resilience**: Build metadata, state history, and artifact availability survive server restarts without external infrastructure (Redis, PostgreSQL, S3).
2. **Crash & In-Flight Recovery**: Any in-flight build interrupted by a restart is deterministically transitioned to `FAILED` with explicit `SERVER_RESTARTED` categorization.
3. **Deterministic Artifact Delivery**: Artifacts are decoupled from ephemeral worker scratch spaces, atomically promoted into durable storage (`workspaces/artifacts/<build_id>/`), verified via SHA-256 digests, and served with explicit lifecycle status headers.
4. **Governed Retention & Janitor Sweeps**: Background retention pruning and startup sweeps ensure disk reclamation while strictly safeguarding durable artifacts.

---

## 2. Storage & Directory Hierarchy (ADR-006)

To eliminate data corruption and premature workspace purging, AL-7 cleanly separates **ephemeral execution workspaces** from **durable artifact storage**:

```text
cloud-build-api/workspaces/
├── nomad_builds.db                 # SQLite DB (WAL mode, busy_timeout=5000ms)
├── nomad_builds.db-wal             # SQLite Write-Ahead Log
├── nomad_builds.db-shm             # SQLite Shared Memory index
├── scratch/                        # Ephemeral: Per-build input payloads & Gradle caches (deleted in finally blocks)
│   └── bld_<id>/
├── outputs/                        # Ephemeral: Raw worker output staging (deleted in finally blocks)
│   └── bld_<id>/
└── artifacts/                      # Durable: Promoted & cryptographically verified binary APKs
    └── bld_<id>/
        └── app-release.apk
```

### SQLite Schema (`nomad_builds.db`)

The database uses standard library `sqlite3` in WAL mode (`PRAGMA journal_mode = WAL;`) with foreign keys enabled (`PRAGMA foreign_keys = ON;`).

```sql
CREATE TABLE IF NOT EXISTS builds (
    build_id TEXT PRIMARY KEY,
    status TEXT NOT NULL,
    project_name TEXT NOT NULL,
    package_name TEXT NOT NULL,
    version_code INTEGER NOT NULL,
    version_name TEXT NOT NULL,
    timeout_seconds INTEGER NOT NULL,
    clean_workspace INTEGER NOT NULL,
    created_at TEXT NOT NULL,
    created_timestamp REAL NOT NULL,
    started_at TEXT,
    started_timestamp REAL,
    finished_at TEXT,
    finished_timestamp REAL,
    duration_seconds REAL,
    error TEXT,
    error_category TEXT,
    log_tail TEXT,
    scratch_dir TEXT,
    output_dir TEXT
);

CREATE TABLE IF NOT EXISTS artifacts (
    artifact_id TEXT PRIMARY KEY,
    build_id TEXT NOT NULL UNIQUE,
    filename TEXT NOT NULL,
    size_bytes INTEGER NOT NULL,
    sha256 TEXT NOT NULL,
    storage_path TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'AVAILABLE',
    created_at TEXT NOT NULL,
    created_timestamp REAL NOT NULL,
    expires_at TEXT NOT NULL,
    expires_timestamp REAL NOT NULL,
    FOREIGN KEY(build_id) REFERENCES builds(build_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_builds_status ON builds(status);
CREATE INDEX IF NOT EXISTS idx_artifacts_expires ON artifacts(expires_timestamp, status);
```

---

## 3. Artifact Lifecycle State Machine (ADR-007)

Artifacts transition through four deterministic states:

```text
   [ Build RUNNING ]
          │
          ▼
    [ SUCCEEDED ] ──(Atomic Promotion)──► [ AVAILABLE ]
          │                                      │
          │                                ┌─────┴─────┐
          │                                │ (TTL)     │ (File Missing)
          ▼                                ▼           ▼
    [ FAILED / TIMEOUT ]              [ EXPIRED ]   [ MISSING ]
```

### State Definitions & HTTP Status Codes

| Lifecycle Status | Condition / Description | HTTP Status | Error Envelope Code | Headers Emitted |
| :--- | :--- | :--- | :--- | :--- |
| `AVAILABLE` | Artifact physically present on disk, SHA-256 verified, retention unexpired. | `200 OK` | N/A | `X-Checksum-SHA256: <digest>`<br>`Content-Type: application/vnd.android.package-archive` |
| `EXPIRED` | Artifact retention period (`ARTIFACT_TTL_SECONDS`, default 1 hr) exceeded. File pruned. | `410 Gone` | `ARTIFACT_EXPIRED` | JSON error envelope |
| `MISSING` | DB records artifact as generated, but underlying file vanished or unreadable. | `404 Not Found` | `ARTIFACT_MISSING` | JSON error envelope |
| `BUILD_NOT_SUCCEEDED` | Client requested download for build in `ACCEPTED`, `RUNNING`, or `FAILED` state. | `409 Conflict` | `BUILD_NOT_SUCCEEDED` | JSON error envelope |
| `BUILD_NOT_FOUND` | Specified `build_id` does not exist in store. | `404 Not Found` | `BUILD_NOT_FOUND` | JSON error envelope |

---

## 4. Crash Consistency & Restart Recovery

### Startup Sequence (`executor.startup_recovery()`)

Upon server boot:

1. **In-Flight Sweep**: Executes `UPDATE builds SET status = 'FAILED', error = 'Build interrupted: Cloud build server was restarted before completion.', error_category = 'SERVER_RESTARTED' WHERE status IN ('ACCEPTED', 'RUNNING');`.
2. **Disk Reconciliation**: Queries all `AVAILABLE` artifacts and checks physical disk existence (`os.path.isfile(art.storage_path)`). Any missing artifact is atomically transitioned to `MISSING`.
3. **Startup Sweep**: Ephemeral `scratch/` and temporary `outputs/` folders are purged. Durable `workspaces/artifacts/` is left intact.
4. **Immediate Expired Sweep**: Scans `artifacts` table for records where `expires_timestamp <= now` and deletes files from disk.

---

## 5. Security & Isolation

- **Path Traversal Protection**: Enforced both in `materializer.py` and API boundary validation. Relative paths starting with `/`, `\`, or `..` are strictly rejected.
- **Log Tail Sanitization**: Cross-platform path normalization scrubs local directory trees from error payloads.
- **SHA-256 Cryptographic Integrity**: Staged copies to durable `artifacts` are verified against the worker-reported hash before status promotion to `SUCCEEDED`.