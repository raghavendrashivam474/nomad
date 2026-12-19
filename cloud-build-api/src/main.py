"""
Nomad Cloud Build API — FastAPI Application (AL-6)

Endpoints:
    GET  /health                        — liveness probe
    POST /api/v1/builds                 — submit a build
    GET  /api/v1/builds/{build_id}      — poll build status
    GET  /api/v1/builds/{build_id}/artifact  — download APK
"""
import os
import uuid
import logging
from datetime import datetime, timezone

from fastapi import FastAPI, HTTPException
from fastapi.responses import FileResponse

from models import (
    BuildRequest,
    BuildSubmissionResponse,
    BuildStatusResponse,
    BuildStatus,
    ArtifactInfo,
)
from state import BuildStateManager
from executor import BuildExecutor

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Application & singletons
# ---------------------------------------------------------------------------
app = FastAPI(
    title="Nomad Cloud Build API",
    version="1.0.0",
    description="Minimal HTTP API exposing the AL-5 cloud build worker.",
)

state_manager = BuildStateManager()
executor = BuildExecutor(state_manager)


# ---------------------------------------------------------------------------
# Health
# ---------------------------------------------------------------------------
@app.get("/health")
def health():
    return {"status": "ok", "service": "nomad-cloud-build-api", "version": "1.0.0"}


# ---------------------------------------------------------------------------
# POST /api/v1/builds
# ---------------------------------------------------------------------------
@app.post(
    "/api/v1/builds",
    status_code=202,
    response_model=BuildSubmissionResponse,
)
def submit_build(request: BuildRequest):
    build_id = (
        f"bld_{datetime.now(timezone.utc).strftime('%Y%m%d_%H%M%S')}_{uuid.uuid4().hex[:12]}"
    )

    record = state_manager.create_build(build_id, request)

    # Map API request → AL-5 worker input contract
    input_data = {
        "build_id": build_id,
        "project_name": request.project_name,
        "package_name": request.package_name,
        "version_code": request.version_code,
        "version_name": request.version_name,
        "files": request.files,
        "timeout_seconds": request.timeout_seconds,
        "clean_workspace": request.clean_workspace,
    }

    executor.submit_build(build_id, input_data)
    logger.info("Build %s accepted", build_id)

    return BuildSubmissionResponse(
        build_id=build_id,
        status=BuildStatus.ACCEPTED,
        message="Build accepted and queued",
        submitted_at=record.submitted_at,
    )


# ---------------------------------------------------------------------------
# GET /api/v1/builds/{build_id}
# ---------------------------------------------------------------------------
@app.get("/api/v1/builds/{build_id}", response_model=BuildStatusResponse)
def get_build_status(build_id: str):
    record = state_manager.get_build(build_id)
    if not record:
        raise HTTPException(
            status_code=404,
            detail={"error": "Build not found", "build_id": build_id},
        )

    artifact = None
    if record.result and record.result.get("artifact"):
        a = record.result["artifact"]
        artifact = ArtifactInfo(
            filename=a.get("filename", "app-debug.apk"),
            size_bytes=a.get("size_bytes", 0),
            sha256=a.get("sha256", ""),
            download_url=f"/api/v1/builds/{build_id}/artifact",
        )

    return BuildStatusResponse(
        build_id=record.build_id,
        status=record.status,
        submitted_at=record.submitted_at,
        started_at=record.started_at,
        completed_at=record.completed_at,
        duration_seconds=record.duration_seconds,
        artifact=artifact,
        error=record.error,
        error_category=record.error_category,
        log_tail=record.log_tail,
    )


# ---------------------------------------------------------------------------
# GET /api/v1/builds/{build_id}/artifact
# ---------------------------------------------------------------------------
@app.get("/api/v1/builds/{build_id}/artifact")
def download_artifact(build_id: str):
    record = state_manager.get_build(build_id)
    if not record:
        raise HTTPException(
            status_code=404,
            detail={"error": "Build not found", "build_id": build_id},
        )

    if record.status != BuildStatus.SUCCEEDED:
        if record.status == BuildStatus.FAILED:
            raise HTTPException(
                status_code=410,
                detail={
                    "error": "Artifact not available",
                    "build_id": build_id,
                    "status": record.status.value,
                },
            )
        raise HTTPException(
            status_code=409,
            detail={
                "error": "Artifact not ready",
                "build_id": build_id,
                "status": record.status.value,
            },
        )

    if not record.artifact_path or not os.path.isfile(record.artifact_path):
        raise HTTPException(
            status_code=404,
            detail={"error": "Artifact file not found on disk"},
        )

    sha = record.result["artifact"].get("sha256", "")
    return FileResponse(
        path=record.artifact_path,
        media_type="application/vnd.android.package-archive",
        filename="app-debug.apk",
        headers={"X-SHA256": sha},
    )


# ---------------------------------------------------------------------------
# Dev entry point
# ---------------------------------------------------------------------------
if __name__ == "__main__":
    import uvicorn

    port = int(os.environ.get("NOMAD_API_PORT", 8000))
    uvicorn.run(app, host="0.0.0.0", port=port)
