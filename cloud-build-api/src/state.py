"""
In-Memory Thread-Safe State Manager with Atomic Admission Control.
Maintains BuildSummary and BuildRecord with FIFO eviction and TTL tracking.
"""
import time
import threading
from collections import OrderedDict
from typing import Optional, List, Dict, Any, Tuple
from dataclasses import dataclass, field
from .models import BuildStatus, ArtifactMetadata, BuildStatusResponse


@dataclass
class BuildRecord:
    build_id: str
    status: BuildStatus
    project_name: str
    package_name: str
    version_code: int
    version_name: str
    timeout_seconds: int
    clean_workspace: bool
    created_at: str
    created_timestamp: float = field(default_factory=time.time)
    started_at: Optional[str] = None
    started_timestamp: Optional[float] = None
    finished_at: Optional[str] = None
    finished_timestamp: Optional[float] = None
    duration_seconds: Optional[float] = None
    artifact: Optional[ArtifactMetadata] = None
    artifact_path: Optional[str] = None
    artifact_expired: bool = False
    error: Optional[str] = None
    error_category: Optional[str] = None
    log_tail: Optional[List[str]] = None
    scratch_dir: Optional[str] = None
    output_dir: Optional[str] = None

    def to_status_response(self, base_url: str = "") -> BuildStatusResponse:
        download_url = None
        if self.status == BuildStatus.SUCCEEDED and self.artifact and not self.artifact_expired:
            download_url = f"{base_url}/api/v1/builds/{self.build_id}/artifact"
        return BuildStatusResponse(
            build_id=self.build_id,
            status=self.status,
            project_name=self.project_name,
            package_name=self.package_name,
            created_at=self.created_at,
            started_at=self.started_at,
            finished_at=self.finished_at,
            duration_seconds=self.duration_seconds,
            artifact=self.artifact,
            artifact_download_url=download_url,
            artifact_expired=self.artifact_expired,
            error=self.error,
            error_category=self.error_category,
            log_tail=self.log_tail,
        )


class BuildStateManager:
    """Thread-safe build state store with capacity admission and FIFO eviction."""

    def __init__(self, max_records: int = 500, max_active: int = 1, max_in_flight: int = 4):
        self._lock = threading.Lock()
        self._records: OrderedDict[str, BuildRecord] = OrderedDict()
        self._max_records = max_records
        self._max_active = max_active
        self._max_in_flight = max_in_flight

    def try_admit_build(self, record: BuildRecord) -> Tuple[bool, str]:
        """
        Atomically check admission capacity and register ACCEPTED record.
        Returns (True, "") on success, or (False, reason) on 503 capacity limit.
        """
        with self._lock:
            in_flight = sum(
                1 for r in self._records.values()
                if r.status in (BuildStatus.ACCEPTED, BuildStatus.RUNNING)
            )
            if in_flight >= self._max_in_flight:
                active = sum(1 for r in self._records.values() if r.status == BuildStatus.RUNNING)
                queued = in_flight - active
                return False, f"Build server capacity reached ({active} active, {queued} queued, max in-flight {self._max_in_flight}). Retry later."

            # Evict oldest terminal records if at capacity
            while len(self._records) >= self._max_records:
                evicted = False
                for k, v in list(self._records.items()):
                    if v.status in (BuildStatus.SUCCEEDED, BuildStatus.FAILED):
                        del self._records[k]
                        evicted = True
                        break
                if not evicted:
                    break

            self._records[record.build_id] = record
            return True, ""

    def get_build(self, build_id: str) -> Optional[BuildRecord]:
        with self._lock:
            return self._records.get(build_id)

    def mark_running(self, build_id: str, started_at_iso: str, scratch_dir: str, output_dir: str):
        with self._lock:
            if build_id in self._records:
                rec = self._records[build_id]
                rec.status = BuildStatus.RUNNING
                rec.started_at = started_at_iso
                rec.started_timestamp = time.time()
                rec.scratch_dir = scratch_dir
                rec.output_dir = output_dir

    def mark_finished(
        self,
        build_id: str,
        status: BuildStatus,
        finished_at_iso: str,
        duration: float,
        artifact: Optional[ArtifactMetadata] = None,
        artifact_path: Optional[str] = None,
        error: Optional[str] = None,
        error_category: Optional[str] = None,
        log_tail: Optional[List[str]] = None,
    ):
        with self._lock:
            if build_id in self._records:
                rec = self._records[build_id]
                rec.status = status
                rec.finished_at = finished_at_iso
                rec.finished_timestamp = time.time()
                rec.duration_seconds = duration
                rec.artifact = artifact
                rec.artifact_path = artifact_path
                rec.error = error
                rec.error_category = error_category
                rec.log_tail = log_tail

    def mark_artifact_expired(self, build_id: str):
        with self._lock:
            if build_id in self._records:
                self._records[build_id].artifact_expired = True

    def get_counts(self) -> Dict[str, int]:
        with self._lock:
            active = sum(1 for r in self._records.values() if r.status == BuildStatus.RUNNING)
            queued = sum(1 for r in self._records.values() if r.status == BuildStatus.ACCEPTED)
            return {
                "active_builds": active,
                "queued_builds": queued,
                "total_tracked_builds": len(self._records),
            }

    def get_expired_terminal_records(self, ttl_seconds: float) -> List[BuildRecord]:
        now = time.time()
        with self._lock:
            results = []
            for rec in self._records.values():
                if rec.status in (BuildStatus.SUCCEEDED, BuildStatus.FAILED):
                    if rec.finished_timestamp and (now - rec.finished_timestamp > ttl_seconds):
                        if not rec.artifact_expired:
                            results.append(rec)
            return results