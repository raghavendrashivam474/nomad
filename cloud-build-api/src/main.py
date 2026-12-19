"""
Nomad Cloud Build API - FastAPI Application (AL-6, post-review revision)

Endpoints:
    GET  /health                              liveness + admission snapshot
    POST /api/v1/builds                       submit a build (202)
    GET  /api/v1/builds/{build_id}            build status (200/404)
    GET  /api/v1/builds/{build_id}/artifact   download verified APK (200/409/410/404)

Deployment security: the development server binds 127.0.0.1 by default.
NOMAD_API_HOST overrides binding only as an explicit deployment decision.
No authentication is implemented in AL-6 (documented limitation).
"""
import logging
import os
import secrets
from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException, Response
from fastapi.responses import FileResponse

from executor import BuildExecutor, BuildAdmissionError
from models import (
    ArtifactInfo,
    BuildRequest,
    BuildStatus,
    BuildStatusResponse,
    BuildSubmissionResponse,
)
from state import BuildStateManager, BuildSummary

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

state_manager = BuildStateManager()
executor = BuildExecutor(
    state_manager,
    max_active=int(os.environ.get("NOMAD_MAX_ACTIVE_BUILDS", "1")),
    max_in_flight=int(os.environ.get("NOMAD_MAX_IN_FLIGHT_BUILDS", "4")),
    artifact_ttl_seconds=int(os.environ.get("NOMAD_ARTIFACT_TTL_SECONDS", "3600")),
    record_ttl_seconds=int(os.environ.get("NOMAD_RECORD_TTL_SECONDS", "86400")),
)


@asynccontextmanager
async def lifespan(app: FastAPI):
    yield
    executor.shutdown()


app = FastAPI(
    title="Nomad Cloud Build API",
    version="1.1.0",
    description=(
        "Minimal HTTP API exposing the AL-5 cloud build worker. "
        "The API is an orchestration layer; the build engine is unchanged."
    ),
    lifespan=lifespan,
)


def _build_input_data(build_id: str, request: BuildRequest) -> dict:
    """Explicit adapter mapping: API schema -> AL-5 INPUT_OUTPUT_CONTRACT."""
    return {
        "build_id": build_id,
        "project_name": request.project_name,
        "package_name": request.package_name,
        "version_code": request.version_code,
        "version_name": request.version_name,
        "files": request.files,
        "timeout_seconds": request.timeout_seconds,
        "clean_workspace": request.clean_workspace,
    }


@app.get("/health")
def health():
    return {
        "status": "ok",
        "service": "nomad-cloud-build-api",
        "version": "1.1.0",
        "admission": executor.admission.snapshot(),
    }


@app.post("/api/v1/builds", status_code=202, response_model=BuildSubmissionResponse)
def submit_build(request: BuildRequest, response: Response):
    # Crypto-random identifier; submission timestamp is metadata (review).
    build_id = f"bld_{secrets.token_hex(8)}"

    files_bytes = sum(len(c.encode("utf-8")) for c in request.files.values())
    summary = BuildSummary(
        project_name=request.project_name,
        package_name=request.package_name,
        version_code=request.version_code,
        version_name=request.version_name,
        file_count=len(request.files),
        files_bytes=files_bytes,
        timeout_seconds=request.timeout_seconds,
    )
    record = state_manager.create_build(build_id, summary)

    try:
        executor.submit_build(build_id, _build_input_data(build_id, request))
    except BuildAdmissionError as exc:
        state_manager.delete_build(build_id)
        response.headers["Retry-After"] = "30"
        raise HTTPException(
            status_code=503,
            detail={
                "error": "Build capacity reached",
                "detail": str(exc),
                "retry_after_seconds": 30,
            },
        )

    logger.info("Build %s accepted for execution", build_id)
    return BuildSubmissionResponse(
        build_id=build_id,
        status=BuildStatus.ACCEPTED,
        message="Build accepted for execution",
        submitted_at=record.submitted_at,
    )


@app.get("/api/v1/builds/{build_id}", response_model=BuildStatusResponse)
def get_build_status(build_id: str):
    record = state_manager.get_build(build_id)
    if not record:
        raise HTTPException(
            status_code=404,
            detail={"error": "Build not found", "build_id": build_id},
        )

    artifact = None
    if record.artifact_sha256 and not record.artifact_expired:
        artifact = ArtifactInfo(
            filename=record.artifact_filename or "app-debug.apk",
            size_bytes=record.artifact_size_bytes or 0,
            sha256=record.artifact_sha256,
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
        artifact_expired=record.artifact_expired,
        error=record.error,
        error_category=record.error_category,
        log_tail=record.log_tail,
    )


@app.get("/api/v1/builds/{build_id}/artifact")
def download_artifact(build_id: str):
    record = state_manager.get_build(build_id)
    if not record:
        raise HTTPException(
            status_code=404,
            detail={"error": "Build not found", "build_id": build_id},
        )

    if record.status != BuildStatus.SUCCEEDED:
        # 409 covers both in-progress and failed builds (review):
        # RUNNING = not ready; FAILED = no artifact was produced.
        raise HTTPException(
            status_code=409,
            detail={
                "error": "Artifact not available for this build state",
                "build_id": build_id,
                "status": record.status.value,
            },
        )

    if (
        record.artifact_expired
        or not record.artifact_path
        or not os.path.isfile(record.artifact_path)
    ):
        # 410 reserved for artifacts that existed but expired/were removed.
        raise HTTPException(
            status_code=410,
            detail={"error": "Artifact expired or removed", "build_id": build_id},
        )

    return FileResponse(
        path=record.artifact_path,
        media_type="application/vnd.android.package-archive",
        filename=record.artifact_filename or "app-debug.apk",
        headers={"X-SHA256": record.artifact_sha256 or ""},
    )


if __name__ == "__main__":
    import uvicorn

    host = os.environ.get("NOMAD_API_HOST", "127.0.0.1")
    port = int(os.environ.get("NOMAD_API_PORT", "8000"))
    uvicorn.run(app, host=host, port=port)
