# Nomad Cloud Build API — AL-6 & AL-7

Lightweight cloud build orchestration API and artifact delivery engine for Nomad.

## Overview
The Cloud Build API accepts project file manifests, schedules Android APK builds via isolated execution environments (local process or containerized `cloud-build-worker`), manages build lifecycles, and serves verified artifacts with SHA-256 checksums.

## Architecture & Features
- **Framework**: FastAPI (ASGI) with Pydantic v2 data models.
- **Persistence (AL-7)**: SQLite in WAL mode (`workspaces/nomad_builds.db`) via Python standard library `sqlite3` (zero external DB dependencies).
- **Restart Recovery (AL-7)**: Automatic crash recovery on server startup; in-flight builds (`PENDING`, `RUNNING`) transition to `FAILED` with diagnostics.
- **Artifact Lifecycle (AL-7)**: Explicit 4-state lifecycle machine (`AVAILABLE`, `EXPIRED`, `MISSING`, `DELETED`) with SHA-256 integrity verification (`X-Checksum-SHA256`).
- **Retention Janitor**: Background sweeps transition expired artifacts (default 24h retention) and reclaim storage.

## API Endpoints
- `GET /health` — Service health and SQLite persistence connectivity status.
- `POST /builds` — Submit project files manifest and admit a build.
- `GET /builds/{build_id}` — Query build status, timing, logs, and error category.
- `GET /builds/{build_id}/artifact` — Stream verified `.apk` artifact with SHA-256 headers.
- `GET /builds/{build_id}/artifact/metadata` — Inspect artifact metadata, status, size, and hash.
- `DELETE /builds/{build_id}/artifact` — Explicitly delete artifact files and mark `DELETED`.

## Development & Testing

### 1. Setup Virtual Environment
```bash
cd cloud-build-api
python -m venv .venv
# Windows:
.venv\Scripts\Activate.ps1
# Linux/macOS:
source .venv/bin/activate
pip install -r requirements.txt
```

### 2. Run Test Suite
```bash
pytest
```

### 3. Run Development Server
```bash
uvicorn src.main:app --host 0.0.0.0 --port 8088 --reload
```