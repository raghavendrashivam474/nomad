"""
Nomad Cloud Build API Server — AL-7 (ADR-006, ADR-007) / AL-11 (Security Hardened)
FastAPI application with bounded admission, SQLite persistence,
durable artifact delivery, deterministic lifecycle states, and token authentication.
"""
import os
import secrets
import logging
import datetime
from contextlib import asynccontextmanager
from typing import Optional
from fastapi import FastAPI, Request, Response, Depends, status
from fastapi.responses import JSONResponse, FileResponse
from fastapi.exceptions import RequestValidationError
from .models import (
    BuildRequest,
    BuildAcceptedResponse,
    BuildStatusResponse,
    HealthResponse,
    ErrorResponse,
    ErrorEnvelope,
    BuildStatus,
    ArtifactLifecycleStatus,
)
from .state import BuildStateManager, BuildRecord
from .executor import BuildExecutor

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s"
)
logger = logging.getLogger("cloud-build-api")

# Configuration resolution
REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

WORKER_SCRIPT = os.getenv(
    "WORKER_SCRIPT_PATH",
    os.path.join(REPO_ROOT, "cloud-build-worker", "src", "worker.py")
)
TEMPLATE_DIR = os.getenv(
    "TEMPLATE_DIR",
    os.path.join(REPO_ROOT, "cloud-build-worker", "templates", "android")
)
WRAPPER_DIR = os.getenv(
    "WRAPPER_DIR",
    os.path.join(REPO_ROOT, "cloud-build-worker", "templates", "gradle_wrapper")
)
SCRATCH_ROOT = os.getenv(
    "SCRATCH_ROOT",
    os.path.join(REPO_ROOT, "cloud-build-api", "workspaces", "scratch")
)
OUTPUT_ROOT = os.getenv(
    "OUTPUT_ROOT",
    os.path.join(REPO_ROOT, "cloud-build-api", "workspaces", "outputs")
)
ARTIFACTS_ROOT = os.getenv(
    "ARTIFACTS_ROOT",
    os.path.join(REPO_ROOT, "cloud-build-api", "workspaces", "artifacts")
)
NOMAD_DB_PATH = os.getenv(
    "NOMAD_DB_PATH",
    os.path.join(REPO_ROOT, "cloud-build-api", "workspaces", "nomad_builds.db")
)

MAX_ACTIVE_WORKERS = int(os.getenv("MAX_ACTIVE_WORKERS", "1"))
MAX_IN_FLIGHT = int(os.getenv("MAX_IN_FLIGHT", "4"))
ARTIFACT_TTL_SECONDS = float(os.getenv("ARTIFACT_TTL_SECONDS", "3600"))

# State and Executor singletons
state_mgr = BuildStateManager(
    db_path=NOMAD_DB_PATH,
    max_active=MAX_ACTIVE_WORKERS,
    max_in_flight=MAX_IN_FLIGHT,
)

executor = BuildExecutor(
    state_manager=state_mgr,
    worker_script_path=WORKER_SCRIPT,
    template_dir=TEMPLATE_DIR,
    wrapper_dir=WRAPPER_DIR,
    scratch_root=SCRATCH_ROOT,
    output_root=OUTPUT_ROOT,
    artifacts_root=ARTIFACTS_ROOT,
    max_active_workers=MAX_ACTIVE_WORKERS,
    artifact_ttl_seconds=ARTIFACT_TTL_SECONDS,
)


def _json_error(status_code: int, code: str, message: str, headers: Optional[dict] = None) -> JSONResponse:
    """Helper returning consistent error JSON envelope."""
    return JSONResponse(
        status_code=status_code,
        content={"error": {"code": code, "message": message}},
        headers=headers or {}
    )


class AuthError(Exception):
    """Custom exception raised when authentication credentials fail."""
    def __init__(self, code: str, message: str, status_code: int = status.HTTP_401_UNAUTHORIZED):
        self.code = code
        self.message = message
        self.status_code = status_code


def verify_auth(request: Request):
    """
    Enforces Bearer token or X-API-Key authentication against NOMAD_AUTH_TOKEN.
    If NOMAD_AUTH_TOKEN is unset or empty, the server operates in unauthenticated dev mode.
    """
    auth_token = os.getenv("NOMAD_AUTH_TOKEN", "").strip()
    if not auth_token:
        return

    # Check Authorization header (Bearer <token>)
    auth_header = request.headers.get("Authorization", "").strip()
    provided_token = ""
    if auth_header.lower().startswith("bearer "):
        provided_token = auth_header[7:].strip()
    elif not provided_token:
        # Check X-API-Key fallback header
        provided_token = request.headers.get("X-API-Key", "").strip()

    if not provided_token or not secrets.compare_digest(provided_token, auth_token):
        raise AuthError(
            code="UNAUTHORIZED",
            message="Valid authentication token required in 'Authorization: Bearer <token>' or 'X-API-Key' header."
        )


@asynccontextmanager
async def lifespan(app: FastAPI):
    auth_configured = bool(os.getenv("NOMAD_AUTH_TOKEN", "").strip())
    if auth_configured:
        logger.info("Security: NOMAD_AUTH_TOKEN is active. Protected endpoints require valid Bearer token.")
    else:
        logger.warning("Security Warning: NOMAD_AUTH_TOKEN is unset. Operating in unauthenticated dev mode.")
    executor.start()
    yield
    executor.shutdown()


app = FastAPI(
    title="Nomad Cloud Build API",
    version="1.0.0-AL6",
    description="HTTP API gateway for remote Android compilation & durable artifact lifecycle",
    lifespan=lifespan,
)


@app.exception_handler(RequestValidationError)
async def validation_exception_handler(request: Request, exc: RequestValidationError):
    errors = exc.errors()
    msg = "; ".join(f"{'.'.join(str(l) for l in e['loc'])}: {e['msg']}" for e in errors)
    return _json_error(
        status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
        code="VALIDATION_ERROR",
        message=f"Request validation failed: {msg}"
    )


@app.exception_handler(AuthError)
async def auth_exception_handler(request: Request, exc: AuthError):
    return _json_error(
        status_code=exc.status_code,
        code=exc.code,
        message=exc.message,
        headers={"WWW-Authenticate": "Bearer"}
    )


@app.get("/health", response_model=HealthResponse)
def get_health():
    """Public operational health and queue diagnostic probe."""
    counts = state_mgr.get_counts()
    return HealthResponse(
        status="healthy",
        version="1.0.0-AL6",
        active_builds=counts["active_builds"],
        queued_builds=counts["queued_builds"],
        total_tracked_builds=counts["total_tracked_builds"],
    )


@app.post(
    "/api/v1/builds",
    status_code=status.HTTP_202_ACCEPTED,
    response_model=BuildAcceptedResponse,
    dependencies=[Depends(verify_auth)],
    responses={
        401: {"model": ErrorResponse, "description": "Authentication required"},
        503: {"model": ErrorResponse, "description": "Server capacity reached"},
        422: {"model": ErrorResponse, "description": "Validation error"},
    }
)
def create_build(req: BuildRequest, request: Request):
    """Submits and admits an Android project build for background compilation."""
    build_id = f"bld_{secrets.token_hex(8)}"
    created_iso = datetime.datetime.now(datetime.timezone.utc).isoformat()

    record = BuildRecord(
        build_id=build_id,
        status=BuildStatus.ACCEPTED,
        project_name=req.project_name,
        package_name=req.package_name,
        version_code=req.version_code,
        version_name=req.version_name,
        timeout_seconds=req.timeout_seconds or 300,
        clean_workspace=req.clean_workspace if req.clean_workspace is not None else True,
        created_at=created_iso,
    )

    admitted, reason = state_mgr.try_admit_build(record)
    if not admitted:
        return _json_error(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            code="CAPACITY_REACHED",
            message=reason,
            headers={"Retry-After": "30"}
        )

    base_url = str(request.base_url).rstrip("/")
    poll_url = f"{base_url}/api/v1/builds/{build_id}"

    executor.submit_build(record, req.model_dump())

    return BuildAcceptedResponse(
        build_id=build_id,
        status=BuildStatus.ACCEPTED,
        created_at=created_iso,
        poll_url=poll_url,
    )


@app.get(
    "/api/v1/builds/{build_id}",
    response_model=BuildStatusResponse,
    dependencies=[Depends(verify_auth)],
    responses={
        401: {"model": ErrorResponse, "description": "Authentication required"},
        404: {"model": ErrorResponse, "description": "Build not found"},
    }
)
def get_build_status(build_id: str, request: Request):
    """Retrieves current lifecycle status, execution duration, and log tail for a build."""
    rec = state_mgr.get_build(build_id)
    if not rec:
        return _json_error(
            status_code=status.HTTP_404_NOT_FOUND,
            code="BUILD_NOT_FOUND",
            message=f"Build ID '{build_id}' was not found."
        )

    base_url = str(request.base_url).rstrip("/")
    return rec.to_status_response(base_url)


@app.get(
    "/api/v1/builds/{build_id}/artifact",
    dependencies=[Depends(verify_auth)],
    responses={
        200: {"description": "Binary APK download"},
        401: {"model": ErrorResponse, "description": "Authentication required"},
        404: {"model": ErrorResponse, "description": "Build or artifact not found"},
        409: {"model": ErrorResponse, "description": "Build has not succeeded"},
        410: {"model": ErrorResponse, "description": "Artifact expired and deleted"},
    }
)
def download_artifact(build_id: str):
    """Streams verified APK artifact binary with X-Checksum-SHA256 header."""
    rec = state_mgr.get_build(build_id)
    if not rec:
        return _json_error(
            status_code=status.HTTP_404_NOT_FOUND,
            code="BUILD_NOT_FOUND",
            message=f"Build ID '{build_id}' not found."
        )

    if rec.status != BuildStatus.SUCCEEDED:
        return _json_error(
            status_code=status.HTTP_409_CONFLICT,
            code="BUILD_NOT_SUCCEEDED",
            message=f"Cannot download artifact for build with status '{rec.status.value}'."
        )

    if rec.artifact_expired or rec.artifact_status == ArtifactLifecycleStatus.EXPIRED:
        return _json_error(
            status_code=status.HTTP_410_GONE,
            code="ARTIFACT_EXPIRED",
            message=f"Artifact retention period has expired for build '{build_id}'."
        )

    if rec.artifact_status == ArtifactLifecycleStatus.MISSING or not rec.artifact_path or not os.path.isfile(rec.artifact_path):
        logger.error(f"Artifact integrity failure: Build {build_id} marked SUCCEEDED but file missing at {rec.artifact_path}")
        state_mgr.update_artifact_status(build_id, ArtifactLifecycleStatus.MISSING)
        return _json_error(
            status_code=status.HTTP_404_NOT_FOUND,
            code="ARTIFACT_MISSING",
            message=f"Artifact file is missing on the build server."
        )

    headers = {}
    if rec.artifact and rec.artifact.sha256:
        headers["X-Checksum-SHA256"] = rec.artifact.sha256

    return FileResponse(
        path=rec.artifact_path,
        media_type="application/vnd.android.package-archive",
        filename=rec.artifact.filename if rec.artifact else f"{build_id}.apk",
        headers=headers,
    )
