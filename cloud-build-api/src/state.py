"""
Nomad Cloud Build API - Build State Manager (AL-6, post-review revision)
Thread-safe in-memory build state with bounded retention.

Review corrections applied:
- Records store summary metadata only; full request payloads are never
  retained (the payload is passed to the execution adapter and released
  when the build callable finishes).
- Bounded record capacity with FIFO eviction of terminal records.
- Terminal records expose completion time for TTL-based expiry.

Documented limitation: state is lost on process restart. Prior build
directories are swept at startup (see executor). AL-7 introduces persistence.
"""
import threading
from collections import OrderedDict
from datetime import datetime, timezone
from typing import List, Optional, Tuple

from models import BuildStatus

MAX_RECORDS = 500


def utcnow_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


class BuildSummary:
    """Lightweight metadata retained per build (no file contents)."""

    def __init__(
        self,
        project_name: str,
        package_name: str,
        version_code: int,
        version_name: str,
        file_count: int,
        files_bytes: int,
        timeout_seconds: int,
    ):
        self.project_name = project_name
        self.package_name = package_name
        self.version_code = version_code
        self.version_name = version_name
        self.file_count = file_count
        self.files_bytes = files_bytes
        self.timeout_seconds = timeout_seconds


class BuildRecord:
    def __init__(self, build_id: str, summary: BuildSummary):
        self.build_id = build_id
        self.summary = summary
        self.status = BuildStatus.ACCEPTED
        self.submitted_at = utcnow_iso()
        self.started_at: Optional[str] = None
        self.completed_at: Optional[str] = None
        self.completed_epoch: Optional[float] = None
        self.duration_seconds: Optional[float] = None
        self.error: Optional[str] = None
        self.error_category: Optional[str] = None
        self.log_tail: Optional[str] = None
        self.artifact_path: Optional[str] = None
        self.artifact_filename: Optional[str] = None
        self.artifact_size_bytes: Optional[int] = None
        self.artifact_sha256: Optional[str] = None
        self.artifact_expired: bool = False


class BuildStateManager:
    def __init__(self, max_records: int = MAX_RECORDS):
        self._builds: "OrderedDict[str, BuildRecord]" = OrderedDict()
        self._lock = threading.Lock()
        self._max_records = max_records

    def create_build(self, build_id: str, summary: BuildSummary) -> BuildRecord:
        with self._lock:
            record = BuildRecord(build_id, summary)
            self._builds[build_id] = record
            self._evict_overflow_locked()
            return record

    def get_build(self, build_id: str) -> Optional[BuildRecord]:
        with self._lock:
            return self._builds.get(build_id)

    def delete_build(self, build_id: str) -> None:
        with self._lock:
            self._builds.pop(build_id, None)

    def update(self, build_id: str, **fields) -> None:
        with self._lock:
            record = self._builds.get(build_id)
            if record is None:
                return
            for key, value in fields.items():
                if hasattr(record, key):
                    setattr(record, key, value)

    def terminal_snapshot(self) -> List[Tuple[str, Optional[float], Optional[str]]]:
        """(build_id, completed_epoch, artifact_path) for terminal builds."""
        with self._lock:
            return [
                (r.build_id, r.completed_epoch, r.artifact_path)
                for r in self._builds.values()
                if r.status in (BuildStatus.SUCCEEDED, BuildStatus.FAILED)
            ]

    def mark_artifact_expired(self, build_id: str) -> None:
        with self._lock:
            record = self._builds.get(build_id)
            if record:
                record.artifact_expired = True
                record.artifact_path = None

    def evict(self, build_id: str) -> None:
        self.delete_build(build_id)

    def _evict_overflow_locked(self) -> None:
        """FIFO-evict oldest terminal records when capacity is exceeded."""
        while len(self._builds) > self._max_records:
            for bid, rec in self._builds.items():
                if rec.status in (BuildStatus.SUCCEEDED, BuildStatus.FAILED):
                    self._builds.pop(bid)
                    break
            else:
                break  # only in-flight records remain; stop evicting
