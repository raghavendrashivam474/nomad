"""
Nomad Cloud Build API - Data Models (AL-6, post-review revision)
Pydantic models for request validation and response formatting.

The external schema wraps the AL-5 INPUT_OUTPUT_CONTRACT; the explicit
field mapping lives in main.submit_build() (adapter responsibility).

Review corrections applied:
- Honest 4-state lifecycle (no invented PREPARING/BUILDING/VERIFYING).
- version_name relaxed to Android's actual requirements (not SemVer).
- files is optional (empty = template default project, matching AL-5 CLI).
- log_tail is size-bounded and sanitized before storage.
- Error categories are NOT redefined here; responses pass through the
  AL-5 worker vocabulary unchanged.
"""
import re
from enum import Enum
from typing import Dict, Optional

from pydantic import BaseModel, Field, field_validator

MAX_TOTAL_FILES_BYTES = 10 * 1024 * 1024  # 10 MB
MAX_FILE_COUNT = 500
MAX_PATH_LENGTH = 200
MAX_LOG_TAIL_CHARS = 4000

_WIN_DRIVE = re.compile(r"^[A-Za-z]:")


class BuildStatus(str, Enum):
    """Externally observable lifecycle states only (ADR-005)."""
    ACCEPTED = "ACCEPTED"
    RUNNING = "RUNNING"
    SUCCEEDED = "SUCCEEDED"
    FAILED = "FAILED"


class BuildRequest(BaseModel):
    """Build submission payload. build_id is generated server-side."""
    project_name: str = Field(..., min_length=1, max_length=100)
    package_name: str = Field(
        ..., pattern=r"^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$"
    )
    version_code: int = Field(..., ge=1)
    version_name: str = Field(..., min_length=1, max_length=64)
    files: Dict[str, str] = Field(default_factory=dict)
    timeout_seconds: int = Field(default=300, ge=30, le=1800)
    clean_workspace: bool = Field(default=True)

    @field_validator("files")
    @classmethod
    def validate_files(cls, v: Dict[str, str]) -> Dict[str, str]:
        if len(v) > MAX_FILE_COUNT:
            raise ValueError(f"file count {len(v)} exceeds limit {MAX_FILE_COUNT}")
        total = 0
        for path, content in v.items():
            if not path or len(path) > MAX_PATH_LENGTH:
                raise ValueError("invalid file path (empty or too long)")
            norm = path.replace("\\", "/")
            if norm.startswith("/") or _WIN_DRIVE.match(norm):
                raise ValueError(f"absolute path not allowed: {path[:60]!r}")
            if ".." in norm.split("/"):
                raise ValueError(f"path traversal not allowed: {path[:60]!r}")
            total += len(content.encode("utf-8"))
        if total > MAX_TOTAL_FILES_BYTES:
            raise ValueError(
                f"total files size {total} exceeds limit {MAX_TOTAL_FILES_BYTES}"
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
    artifact_expired: bool = False
    error: Optional[str] = None
    error_category: Optional[str] = None
    log_tail: Optional[str] = None
