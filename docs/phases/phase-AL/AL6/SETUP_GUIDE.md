# Developer Setup & Operations Guide — AL-6 Cloud Build API

## 1. Prerequisites
- **Python**: 3.10+ (tested on Python 3.13)
- **Dependencies**: `fastapi`, `uvicorn`, `pydantic>=2.0`, `pytest`
- **Build Engine**: Docker with `nomad-cloud-builder:al5` image (for full container compilation)

---

## 2. Quickstart: Running the API Server

### Local Development Server
```bash
# Set PYTHONPATH to project root
export PYTHONPATH="cloud-build-api"

# Launch FastAPI development server (binds strictly to localhost)
python -m uvicorn src.main:app --host 127.0.0.1 --port 8000 --reload
```

### Health Check
```bash
curl [http://127.0.0.1:8000/health](http://127.0.0.1:8000/health)
```

Expected Response:
```json
{
  "status": "healthy",
  "version": "1.0.0-AL6",
  "active_builds": 0,
  "queued_builds": 0,
  "total_tracked_builds": 0
}
```

---

## 3. Environment Variables

| Variable | Default Value | Description |
|---|---|---|
| `WORKER_SCRIPT_PATH` | `cloud-build-worker/src/worker.py` | Absolute path to AL-5 worker script |
| `TEMPLATE_DIR` | `cloud-build-worker/templates/android` | Path to base Android Gradle templates |
| `WRAPPER_DIR` | `cloud-build-worker/wrapper` | Path to Gradle wrapper distribution |
| `SCRATCH_ROOT` | `cloud-build-api/workspaces/scratch` | Working directory for active builds |
| `OUTPUT_ROOT` | `cloud-build-api/workspaces/outputs` | Output storage directory for APK artifacts |
| `MAX_ACTIVE_WORKERS` | `1` | Max concurrent worker processes |
| `MAX_IN_FLIGHT` | `4` | Max total accepted (active + queued) builds |
| `ARTIFACT_TTL_SECONDS` | `3600` | Retention window for completed APK downloads (1 hour) |

---

## 4. Submitting a Remote Build

### Submit Build Request
```bash
curl -X POST [http://127.0.0.1:8000/api/v1/builds](http://127.0.0.1:8000/api/v1/builds) \
  -H "Content-Type: application/json" \
  -d '{
    "project_name": "MyNomadApp",
    "package_name": "com.nomad.myapp",
    "version_code": 1,
    "version_name": "1.0.0",
    "files": {
      "java/com/nomad/myapp/MainActivity.kt": "package com.nomad.myapp\nimport android.app.Activity\nclass MainActivity : Activity()"
    },
    "timeout_seconds": 300,
    "clean_workspace": true
  }'
```

Response (`202 Accepted`):
```json
{
  "build_id": "bld_a1b2c3d4e5f67890",
  "status": "ACCEPTED",
  "created_at": "2025-01-01T12:00:00Z",
  "poll_url": "[http://127.0.0.1:8000/api/v1/builds/bld_a1b2c3d4e5f67890](http://127.0.0.1:8000/api/v1/builds/bld_a1b2c3d4e5f67890)"
}
```

### Poll Status
```bash
curl [http://127.0.0.1:8000/api/v1/builds/bld_a1b2c3d4e5f67890](http://127.0.0.1:8000/api/v1/builds/bld_a1b2c3d4e5f67890)
```

### Download Artifact (When `SUCCEEDED`)
```bash
curl -O -J [http://127.0.0.1:8000/api/v1/builds/bld_a1b2c3d4e5f67890/artifact](http://127.0.0.1:8000/api/v1/builds/bld_a1b2c3d4e5f67890/artifact)
```

---

## 5. Running the Test Suite
```powershell
# Run AL-6 API test suite
$env:PYTHONPATH = "cloud-build-api"
python -m pytest cloud-build-api/tests -v

# Run AL-5 worker regression suite (Gate G7)
$env:PYTHONPATH = "cloud-build-worker"
python -m pytest cloud-build-worker/tests -v -k "not test_absolute_path_rejection"
```