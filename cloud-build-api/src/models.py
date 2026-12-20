"""
Data Models and Enums for Nomad Cloud Build API — AL-6 / AL-7.
Pydantic v2 schemas for request validation, state tracking, and responses.
"""
from enum import Enum
from typing import Optional, Dict, List, Any
from pydantic import BaseModel, Field, field_validator
import re


class BuildStatus(str, Enum):
    ACCEPTED = "ACCEPTED"
    RUNNING = "RUNNING"
    SUCCEEDED = "SUCCEEDED"
    FAILED = "FAILED"


class ArtifactLifecycleStatus(str, Enum):
    AVAILABLE = "AVAILABLE"
    EXPIRED = "EXPIRED"
    MISSING = "MISSING"
    DELETED = "DELETED"


class ErrorEnvelope(BaseModel):
    code: str
    message: str


class ErrorResponse(BaseModel):
    error: ErrorEnvelope


class ArtifactMetadata(BaseModel):
    artifact_id: Optional[str] = None
    filename: str
    size_bytes: int
    sha256: str
    path: Optional[str] = None
    status: Optional[ArtifactLifecycleStatus] = ArtifactLifecycleStatus.AVAILABLE
    created_at: Optional[str] = None
    expires_at: Optional[str] = None


class BuildRequest(BaseModel):
    project_name: str = Field(default="NomadApp", min_length=1, max_length=100)
    package_name: str = Field(default="com.nomad.app", min_length=3, max_length=150)
    version_code: int = Field(default=1, ge=1, le=2147483647)
    version_name: str = Field(default="1.0", min_length=1, max_length=50)
    files: Optional[Dict[str, str]] = Field(default_factory=dict)
    timeout_seconds: Optional[int] = Field(default=300, ge=10, le=900)
    clean_workspace: Optional[bool] = Field(default=True)

    @field_validator("project_name")
    @classmethod
    def validate_project_name(cls, v: str) -> str:
        if not re.match(r"^[A-Za-z0-9_-]+$", v):
            raise ValueError("project_name must contain only alphanumeric characters, underscores, or hyphens")
        return v

    @field_validator("package_name")
    @classmethod
    def validate_package_name(cls, v: str) -> str:
        if not re.match(r"^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$", v):
            raise ValueError(f"Invalid Android package name: '{v}'")
        return v

    @field_validator("version_name")
    @classmethod
    def validate_version_name(cls, v: str) -> str:
        if not re.match(r"^[A-Za-z0-9._\-+]+$", v):
            raise ValueError(f"Invalid version_name: '{v}' (allowed: letters, digits, dots, dashes, underscores, plus)")
        return v

    @field_validator("files")
    @classmethod
    def validate_files(cls, v: Optional[Dict[str, str]]) -> Dict[str, str]:
        if v is None:
            return {}
        if len(v) > 200:
            raise ValueError(f"Too many files submitted ({len(v)} > 200 limit)")
        for path_str, content in v.items():
            if not path_str or not path_str.strip():
                raise ValueError("Empty file path rejected")
            norm = path_str.replace("\\", "/").strip()
            if norm.startswith("/") or norm.startswith("\\"):
                raise ValueError(f"Absolute file path rejected: '{path_str}'")
            if re.match(r"^[a-zA-Z]:", norm):
                raise ValueError(f"Windows drive-letter path rejected: '{path_str}'")
            parts = norm.split("/")
            if ".." in parts or "." in parts:
                raise ValueError(f"Path traversal sequence rejected: '{path_str}'")
            if len(content.encode("utf-8")) > 5 * 1024 * 1024:
                raise ValueError(f"File '{path_str}' exceeds 5MB size limit")
        return v


class BuildAcceptedResponse(BaseModel):
    build_id: str
    status: BuildStatus = BuildStatus.ACCEPTED
    created_at: str
    poll_url: str


class BuildStatusResponse(BaseModel):
    build_id: str
    status: BuildStatus
    project_name: str
    package_name: str
    created_at: str
    started_at: Optional[str] = None
    finished_at: Optional[str] = None
    duration_seconds: Optional[float] = None
    artifact: Optional[ArtifactMetadata] = None
    artifact_download_url: Optional[str] = None
    artifact_expired: bool = False
    artifact_lifecycle_status: Optional[ArtifactLifecycleStatus] = None
    error: Optional[str] = None
    error_category: Optional[str] = None
    log_tail: Optional[List[str]] = None


class HealthResponse(BaseModel):
    status: str
    version: str
    active_builds: int
    queued_builds: int
    total_tracked_builds: int
