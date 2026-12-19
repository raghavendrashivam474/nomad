"""
Nomad Cloud Build API — Data Models (AL-6)
Pydantic models for request validation and response formatting.
"""
from pydantic import BaseModel, Field, field_validator
from typing import Dict, Optional
from enum import Enum

MAX_TOTAL_FILES_SIZE = 10 * 1024 * 1024  # 10 MB


class BuildStatus(str, Enum):
    ACCEPTED  = "ACCEPTED"
    PREPARING = "PREPARING"
    BUILDING  = "BUILDING"
    VERIFYING = "VERIFYING"
    SUCCEEDED = "SUCCEEDED"
    FAILED    = "FAILED"


class BuildRequest(BaseModel):
    """Incoming build submission payload.

    Wraps the AL-5 INPUT_OUTPUT_CONTRACT fields.
    The API generates build_id internally; the client does not supply it.
    """
    project_name: str = Field(..., min_length=1, max_length=100)
    package_name: str = Field(
        ...,
        pattern=r"^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$",
    )
    version_code: int = Field(..., ge=1)
    version_name: str = Field(..., pattern=r"^\d+\.\d+\.\d+$")
    files: Dict[str, str] = Field(..., min_length=1)
    timeout_seconds: int = Field(default=300, ge=30, le=1800)
    clean_workspace: bool = Field(default=True)

    @field_validator("files")
    @classmethod
    def validate_file_paths(cls, v: Dict[str, str]) -> Dict[str, str]:
        total_size = 0
        for path, content in v.items():
            if path.startswith("/") or path.startswith("\\"):
                raise ValueError(f"Absolute path not allowed: {path}")
            if ".." in path:
                raise ValueError(f"Path traversal not allowed: {path}")
            total_size += len(content.encode("utf-8"))
        if total_size > MAX_TOTAL_FILES_SIZE:
            raise ValueError(
                f"Total file size {total_size} exceeds limit {MAX_TOTAL_FILES_SIZE}"
            )
        return v


class BuildSubmissionResponse(BaseModel):
    build_id: str
    status: BuildStatus
    message: str
    submitted_at: str


class ArtifactInfo(BaseModel):
    filename: str
    size_bytes: int
    sha256: str
    download_url: str


class BuildStatusResponse(BaseModel):
    build_id: str
    status: BuildStatus
    submitted_at: str
    started_at: Optional[str] = None
    completed_at: Optional[str] = None
    duration_seconds: Optional[float] = None
    artifact: Optional[ArtifactInfo] = None
    error: Optional[str] = None
    error_category: Optional[str] = None
    log_tail: Optional[str] = None


class ErrorResponse(BaseModel):
    error: str
    build_id: Optional[str] = None
    details: Optional[list] = None
