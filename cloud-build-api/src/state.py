"""
Nomad Cloud Build API — Build State Manager (AL-6)
Thread-safe in-memory build state tracking.

Limitation (AL-6): State is lost on process restart.
This is documented and acceptable for the initial single-instance deployment.
AL-7 will introduce persistence.
"""
import threading
from typing import Dict, Optional
from datetime import datetime, timezone

from models import BuildStatus, BuildRequest


class BuildRecord:
    """Mutable record for a single build's lifecycle."""

    def __init__(self, build_id: str, request: BuildRequest):
        self.build_id = build_id
        self.request = request
        self.status = BuildStatus.ACCEPTED
        self.submitted_at = datetime.now(timezone.utc).isoformat()
        self.started_at: Optional[str] = None
        self.completed_at: Optional[str] = None
        self.duration_seconds: Optional[float] = None
        self.result: Optional[dict] = None
        self.error: Optional[str] = None
        self.error_category: Optional[str] = None
        self.log_tail: Optional[str] = None
        self.artifact_path: Optional[str] = None


class BuildStateManager:
    """Thread-safe in-memory store for build records."""

    def __init__(self):
        self._builds: Dict[str, BuildRecord] = {}
        self._lock = threading.Lock()

    def create_build(self, build_id: str, request: BuildRequest) -> BuildRecord:
        with self._lock:
            record = BuildRecord(build_id, request)
            self._builds[build_id] = record
            return record

    def get_build(self, build_id: str) -> Optional[BuildRecord]:
        with self._lock:
            return self._builds.get(build_id)

    def update_status(self, build_id: str, status: BuildStatus, **kwargs) -> None:
        with self._lock:
            record = self._builds.get(build_id)
            if record:
                record.status = status
                for key, value in kwargs.items():
                    if hasattr(record, key):
                        setattr(record, key, value)
