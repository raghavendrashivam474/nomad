"""
Build State Manager for Nomad Cloud Build API — AL-7 (ADR-006, ADR-007).
Maintains in-memory state with synchronous SQLite persistence write-through.
"""
import os
import time
import threading
from collections import OrderedDict
from typing import Optional, List, Dict, Any, Tuple
from dataclasses import dataclass, field
from .models import BuildStatus, ArtifactMetadata, ArtifactLifecycleStatus, BuildStatusResponse
from .store import BuildStore, ArtifactRecord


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
    artifact_status: Optional[ArtifactLifecycleStatus] = None
    error: Optional[str] = None
    error_category: Optional[str] = None
    log_tail: Optional[List[str]] = None
    scratch_dir: Optional[str] = None
    output_dir: Optional[str] = None

    def to_status_response(self, base_url: str = "") -> BuildStatusResponse:
        download_url = None
        is_expired = self.artifact_expired or (self.artifact_status == ArtifactLifecycleStatus.EXPIRED)
        if self.status == BuildStatus.SUCCEEDED and self.artifact and not is_expired:
            download_url = f"{base_url}/api/v1/builds/{self.build_id}/artifact"
        
        art_status = self.artifact_status
        if not art_status and self.artifact:
            art_status = ArtifactLifecycleStatus.EXPIRED if is_expired else ArtifactLifecycleStatus.AVAILABLE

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
            artifact_expired=is_expired,
            artifact_lifecycle_status=art_status,
            error=self.error,
            error_category=self.error_category,
            log_tail=self.log_tail,
        )


class BuildStateManager:
    """Thread-safe build state store backed by synchronized SQLite persistence."""

    def __init__(
        self,
        db_path: Optional[str] = None,
        max_records: int = 500,
        max_active: int = 1,
        max_in_flight: int = 4
    ):
        self._lock = threading.RLock()
        self._records: OrderedDict[str, BuildRecord] = OrderedDict()
        self._max_records = max_records
        self._max_active = max_active
        self._max_in_flight = max_in_flight

        if db_path is None:
            db_path = ":memory:"
        self.store = BuildStore(db_path)
        self._load_from_store()

    def _load_from_store(self):
        """Reconstruct in-memory records from persistent SQLite store on boot."""
        with self._lock:
            all_blds = self.store.get_all_builds()
            for raw in all_blds:
                art_meta = None
                art_path = None
                art_expired = False
                art_status = None
                if raw.get("artifact"):
                    art_rec: ArtifactRecord = raw["artifact"]
                    art_meta = art_rec.to_metadata()
                    art_path = art_rec.storage_path
                    art_status = art_rec.status
                    art_expired = (art_rec.status == ArtifactLifecycleStatus.EXPIRED)

                rec = BuildRecord(
                    build_id=raw["build_id"],
                    status=BuildStatus(raw["status"]),
                    project_name=raw["project_name"],
                    package_name=raw["package_name"],
                    version_code=raw["version_code"],
                    version_name=raw["version_name"],
                    timeout_seconds=raw["timeout_seconds"],
                    clean_workspace=raw["clean_workspace"],
                    created_at=raw["created_at"],
                    created_timestamp=raw["created_timestamp"],
                    started_at=raw.get("started_at"),
                    started_timestamp=raw.get("started_timestamp"),
                    finished_at=raw.get("finished_at"),
                    finished_timestamp=raw.get("finished_timestamp"),
                    duration_seconds=raw.get("duration_seconds"),
                    artifact=art_meta,
                    artifact_path=art_path,
                    artifact_expired=art_expired,
                    artifact_status=art_status,
                    error=raw.get("error"),
                    error_category=raw.get("error_category"),
                    log_tail=raw.get("log_tail"),
                    scratch_dir=raw.get("scratch_dir"),
                    output_dir=raw.get("output_dir"),
                )
                self._records[rec.build_id] = rec

    def try_admit_build(self, record: BuildRecord) -> Tuple[bool, str]:
        with self._lock:
            in_flight = sum(
                1 for r in self._records.values()
                if r.status in (BuildStatus.ACCEPTED, BuildStatus.RUNNING)
                and r.build_id != record.build_id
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

            # Persist to SQLite
            self.store.try_admit_build(
                build_id=record.build_id,
                project_name=record.project_name,
                package_name=record.package_name,
                version_code=record.version_code,
                version_name=record.version_name,
                timeout_seconds=record.timeout_seconds,
                clean_workspace=record.clean_workspace,
                created_at_iso=record.created_at,
                created_timestamp=record.created_timestamp,
                max_in_flight=self._max_in_flight,
                max_records=self._max_records,
            )
            self._records[record.build_id] = record
            return True, ""

    def get_build(self, build_id: str) -> Optional[BuildRecord]:
        with self._lock:
            return self._records.get(build_id)

    def mark_running(self, build_id: str, started_at_iso: str, scratch_dir: str, output_dir: str):
        now_ts = time.time()
        with self._lock:
            if build_id in self._records:
                rec = self._records[build_id]
                rec.status = BuildStatus.RUNNING
                rec.started_at = started_at_iso
                rec.started_timestamp = now_ts
                rec.scratch_dir = scratch_dir
                rec.output_dir = output_dir
            self.store.mark_running(build_id, started_at_iso, now_ts, scratch_dir, output_dir)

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
        now_ts = time.time()
        with self._lock:
            if build_id in self._records:
                rec = self._records[build_id]
                rec.status = status
                rec.finished_at = finished_at_iso
                rec.finished_timestamp = now_ts
                rec.duration_seconds = duration
                rec.artifact = artifact
                rec.artifact_path = artifact_path
                rec.error = error
                rec.error_category = error_category
                rec.log_tail = log_tail

            self.store.mark_finished(
                build_id=build_id,
                status=status,
                finished_at_iso=finished_at_iso,
                finished_timestamp=now_ts,
                duration_seconds=duration,
                error=error,
                error_category=error_category,
                log_tail=log_tail,
            )
            if artifact and artifact_path and status == BuildStatus.SUCCEEDED:
                art_id = artifact.artifact_id or f"art_{build_id[4:] if build_id.startswith('bld_') else build_id}"
                art_rec = ArtifactRecord(
                    artifact_id=art_id,
                    build_id=build_id,
                    filename=artifact.filename,
                    size_bytes=artifact.size_bytes,
                    sha256=artifact.sha256,
                    storage_path=artifact_path,
                    status=ArtifactLifecycleStatus.AVAILABLE,
                    created_at=finished_at_iso,
                    created_timestamp=now_ts,
                    expires_at="",
                    expires_timestamp=now_ts + 3600.0,
                )
                self.store.register_artifact(art_rec)

    def register_artifact(self, artifact_record: ArtifactRecord):
        with self._lock:
            if artifact_record.build_id in self._records:
                rec = self._records[artifact_record.build_id]
                rec.artifact = artifact_record.to_metadata()
                rec.artifact_path = artifact_record.storage_path
                rec.artifact_status = artifact_record.status
            self.store.register_artifact(artifact_record)

    def mark_artifact_expired(self, build_id: str):
        with self._lock:
            if build_id in self._records:
                self._records[build_id].artifact_expired = True
                self._records[build_id].artifact_status = ArtifactLifecycleStatus.EXPIRED
            self.store.update_artifact_status(build_id, ArtifactLifecycleStatus.EXPIRED)

    def update_artifact_status(self, build_id: str, status: ArtifactLifecycleStatus):
        with self._lock:
            if build_id in self._records:
                self._records[build_id].artifact_status = status
                if status == ArtifactLifecycleStatus.EXPIRED:
                    self._records[build_id].artifact_expired = True
            self.store.update_artifact_status(build_id, status)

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

    def recover_interrupted_builds(self, finished_at_iso: str) -> int:
        now_ts = time.time()
        with self._lock:
            for rec in self._records.values():
                if rec.status in (BuildStatus.ACCEPTED, BuildStatus.RUNNING):
                    rec.status = BuildStatus.FAILED
                    rec.finished_at = finished_at_iso
                    rec.finished_timestamp = now_ts
                    rec.error = 'Build interrupted: Cloud build server was restarted before completion.'
                    rec.error_category = 'SERVER_RESTARTED'
            return self.store.recover_interrupted_builds(finished_at_iso, now_ts)

    def get_available_artifacts(self) -> List[ArtifactRecord]:
        return self.store.get_available_artifacts()
