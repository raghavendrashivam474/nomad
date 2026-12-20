"""
SQLite Persistence Engine for Nomad Cloud Build API — AL-7 (ADR-006, ADR-007).
Provides durable, thread-safe, crash-consistent storage for build records and artifacts.
"""
import os
import json
import time
import sqlite3
import logging
import threading
from enum import Enum
from typing import Optional, List, Dict, Any, Tuple
from dataclasses import dataclass, field
from .models import BuildStatus, ArtifactMetadata

logger = logging.getLogger("cloud-build-api.store")


class ArtifactLifecycleStatus(str, Enum):
    AVAILABLE = "AVAILABLE"
    EXPIRED = "EXPIRED"
    MISSING = "MISSING"
    DELETED = "DELETED"


@dataclass
class ArtifactRecord:
    artifact_id: str
    build_id: str
    filename: str
    size_bytes: int
    sha256: str
    storage_path: str
    status: ArtifactLifecycleStatus = ArtifactLifecycleStatus.AVAILABLE
    created_at: str = ""
    created_timestamp: float = 0.0
    expires_at: str = ""
    expires_timestamp: float = 0.0

    def to_metadata(self) -> ArtifactMetadata:
        return ArtifactMetadata(
            filename=self.filename,
            size_bytes=self.size_bytes,
            sha256=self.sha256,
            path=self.storage_path,
        )


class BuildStore:
    """Thread-safe SQLite storage engine for builds and artifacts."""

    def __init__(self, db_path: str):
        self.db_path = os.path.abspath(db_path)
        os.makedirs(os.path.dirname(self.db_path), exist_ok=True)
        self._lock = threading.RLock()
        self._init_db()

    def _get_connection(self) -> sqlite3.Connection:
        conn = sqlite3.connect(
            self.db_path,
            timeout=10.0,
            check_same_thread=False,
            isolation_level=None  # autocommit mode; explicit BEGIN/COMMIT used where needed
        )
        conn.row_factory = sqlite3.Row
        # Enable WAL mode, busy timeout, and foreign key enforcement
        conn.execute("PRAGMA journal_mode = WAL;")
        conn.execute("PRAGMA busy_timeout = 5000;")
        conn.execute("PRAGMA foreign_keys = ON;")
        conn.execute("PRAGMA synchronous = NORMAL;")
        return conn

    def _init_db(self):
        """Create schema tables and indexes if they do not exist."""
        with self._lock:
            conn = self._get_connection()
            try:
                conn.execute("""
                    CREATE TABLE IF NOT EXISTS builds (
                        build_id TEXT PRIMARY KEY,
                        status TEXT NOT NULL,
                        project_name TEXT NOT NULL,
                        package_name TEXT NOT NULL,
                        version_code INTEGER NOT NULL,
                        version_name TEXT NOT NULL,
                        timeout_seconds INTEGER NOT NULL,
                        clean_workspace INTEGER NOT NULL,
                        created_at TEXT NOT NULL,
                        created_timestamp REAL NOT NULL,
                        started_at TEXT,
                        started_timestamp REAL,
                        finished_at TEXT,
                        finished_timestamp REAL,
                        duration_seconds REAL,
                        error TEXT,
                        error_category TEXT,
                        log_tail TEXT,
                        scratch_dir TEXT,
                        output_dir TEXT
                    );
                """)
                conn.execute("""
                    CREATE TABLE IF NOT EXISTS artifacts (
                        artifact_id TEXT PRIMARY KEY,
                        build_id TEXT NOT NULL UNIQUE,
                        filename TEXT NOT NULL,
                        size_bytes INTEGER NOT NULL,
                        sha256 TEXT NOT NULL,
                        storage_path TEXT NOT NULL,
                        status TEXT NOT NULL,
                        created_at TEXT NOT NULL,
                        created_timestamp REAL NOT NULL,
                        expires_at TEXT NOT NULL,
                        expires_timestamp REAL NOT NULL,
                        FOREIGN KEY (build_id) REFERENCES builds(build_id) ON DELETE CASCADE
                    );
                """)
                conn.execute("CREATE INDEX IF NOT EXISTS idx_builds_status ON builds(status);")
                conn.execute("CREATE INDEX IF NOT EXISTS idx_builds_created ON builds(created_timestamp);")
                conn.execute("CREATE INDEX IF NOT EXISTS idx_artifacts_status ON artifacts(status);")
                conn.execute("CREATE INDEX IF NOT EXISTS idx_artifacts_expires ON artifacts(expires_timestamp);")
            finally:
                conn.close()

    def try_admit_build(
        self,
        build_id: str,
        project_name: str,
        package_name: str,
        version_code: int,
        version_name: str,
        timeout_seconds: int,
        clean_workspace: bool,
        created_at_iso: str,
        created_timestamp: float,
        max_in_flight: int = 4,
        max_records: int = 500,
    ) -> Tuple[bool, str]:
        """Atomically check admission limits and insert ACCEPTED record."""
        with self._lock:
            conn = self._get_connection()
            try:
                conn.execute("BEGIN IMMEDIATE;")
                # Check in-flight builds
                cursor = conn.execute(
                    "SELECT status, COUNT(*) as cnt FROM builds WHERE status IN ('ACCEPTED', 'RUNNING') GROUP BY status;"
                )
                rows = cursor.fetchall()
                active = 0
                queued = 0
                for r in rows:
                    if r["status"] == "RUNNING":
                        active = r["cnt"]
                    elif r["status"] == "ACCEPTED":
                        queued = r["cnt"]
                in_flight = active + queued

                if in_flight >= max_in_flight:
                    conn.execute("ROLLBACK;")
                    return False, f"Build server capacity reached ({active} active, {queued} queued, max in-flight {max_in_flight}). Retry later."

                # FIFO record eviction if total records reach capacity
                cursor = conn.execute("SELECT COUNT(*) as total FROM builds;")
                total = cursor.fetchone()["total"]
                if total >= max_records:
                    excess = (total - max_records) + 1
                    conn.execute("""
                        DELETE FROM builds WHERE build_id IN (
                            SELECT build_id FROM builds 
                            WHERE status IN ('SUCCEEDED', 'FAILED') 
                            ORDER BY created_timestamp ASC 
                            LIMIT ?
                        );
                    """, (excess,))

                conn.execute("""
                    INSERT INTO builds (
                        build_id, status, project_name, package_name, version_code, version_name,
                        timeout_seconds, clean_workspace, created_at, created_timestamp
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """, (
                    build_id,
                    BuildStatus.ACCEPTED.value,
                    project_name,
                    package_name,
                    version_code,
                    version_name,
                    timeout_seconds,
                    1 if clean_workspace else 0,
                    created_at_iso,
                    created_timestamp
                ))
                conn.execute("COMMIT;")
                return True, ""
            except Exception as e:
                try:
                    conn.execute("ROLLBACK;")
                except Exception:
                    pass
                logger.error(f"Failed to admit build {build_id}: {e}")
                raise
            finally:
                conn.close()

    def get_build(self, build_id: str) -> Optional[Dict[str, Any]]:
        """Retrieve build record joined with artifact metadata."""
        with self._lock:
            conn = self._get_connection()
            try:
                cursor = conn.execute("""
                    SELECT 
                        b.*,
                        a.artifact_id, a.filename as art_filename, a.size_bytes as art_size_bytes,
                        a.sha256 as art_sha256, a.storage_path as art_storage_path,
                        a.status as art_status, a.expires_at as art_expires_at,
                        a.expires_timestamp as art_expires_timestamp
                    FROM builds b
                    LEFT JOIN artifacts a ON b.build_id = a.build_id
                    WHERE b.build_id = ?;
                """, (build_id,))
                row = cursor.fetchone()
                if not row:
                    return None

                d = dict(row)
                d["clean_workspace"] = bool(d["clean_workspace"])
                if d.get("log_tail"):
                    try:
                        d["log_tail"] = json.loads(d["log_tail"])
                    except Exception:
                        d["log_tail"] = [d["log_tail"]]
                else:
                    d["log_tail"] = []

                if d.get("artifact_id"):
                    d["artifact"] = ArtifactRecord(
                        artifact_id=d["artifact_id"],
                        build_id=d["build_id"],
                        filename=d["art_filename"],
                        size_bytes=d["art_size_bytes"],
                        sha256=d["art_sha256"],
                        storage_path=d["art_storage_path"],
                        status=ArtifactLifecycleStatus(d["art_status"]),
                        expires_at=d["art_expires_at"],
                        expires_timestamp=d["art_expires_timestamp"],
                    )
                else:
                    d["artifact"] = None
                return d
            finally:
                conn.close()

    def mark_running(self, build_id: str, started_at_iso: str, started_timestamp: float, scratch_dir: str, output_dir: str):
        with self._lock:
            conn = self._get_connection()
            try:
                conn.execute("""
                    UPDATE builds SET
                        status = ?,
                        started_at = ?,
                        started_timestamp = ?,
                        scratch_dir = ?,
                        output_dir = ?
                    WHERE build_id = ?;
                """, (BuildStatus.RUNNING.value, started_at_iso, started_timestamp, scratch_dir, output_dir, build_id))
            finally:
                conn.close()

    def mark_finished(
        self,
        build_id: str,
        status: BuildStatus,
        finished_at_iso: str,
        finished_timestamp: float,
        duration_seconds: float,
        error: Optional[str] = None,
        error_category: Optional[str] = None,
        log_tail: Optional[List[str]] = None,
    ):
        with self._lock:
            conn = self._get_connection()
            try:
                log_tail_json = json.dumps(log_tail) if log_tail is not None else None
                conn.execute("""
                    UPDATE builds SET
                        status = ?,
                        finished_at = ?,
                        finished_timestamp = ?,
                        duration_seconds = ?,
                        error = ?,
                        error_category = ?,
                        log_tail = ?
                    WHERE build_id = ?;
                """, (
                    status.value,
                    finished_at_iso,
                    finished_timestamp,
                    duration_seconds,
                    error,
                    error_category,
                    log_tail_json,
                    build_id
                ))
            finally:
                conn.close()

    def register_artifact(self, artifact: ArtifactRecord):
        """Atomically register a verified durable artifact."""
        with self._lock:
            conn = self._get_connection()
            try:
                conn.execute("""
                    INSERT OR REPLACE INTO artifacts (
                        artifact_id, build_id, filename, size_bytes, sha256,
                        storage_path, status, created_at, created_timestamp,
                        expires_at, expires_timestamp
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """, (
                    artifact.artifact_id,
                    artifact.build_id,
                    artifact.filename,
                    artifact.size_bytes,
                    artifact.sha256,
                    artifact.storage_path,
                    artifact.status.value,
                    artifact.created_at,
                    artifact.created_timestamp,
                    artifact.expires_at,
                    artifact.expires_timestamp
                ))
            finally:
                conn.close()

    def update_artifact_status(self, build_id: str, status: ArtifactLifecycleStatus):
        with self._lock:
            conn = self._get_connection()
            try:
                conn.execute("""
                    UPDATE artifacts SET status = ? WHERE build_id = ?;
                """, (status.value, build_id))
            finally:
                conn.close()

    def get_expired_artifacts(self, now_timestamp: float) -> List[ArtifactRecord]:
        """Fetch all AVAILABLE artifacts whose expires_timestamp has passed."""
        with self._lock:
            conn = self._get_connection()
            try:
                cursor = conn.execute("""
                    SELECT * FROM artifacts 
                    WHERE status = ? AND expires_timestamp <= ?;
                """, (ArtifactLifecycleStatus.AVAILABLE.value, now_timestamp))
                rows = cursor.fetchall()
                results = []
                for r in rows:
                    results.append(ArtifactRecord(
                        artifact_id=r["artifact_id"],
                        build_id=r["build_id"],
                        filename=r["filename"],
                        size_bytes=r["size_bytes"],
                        sha256=r["sha256"],
                        storage_path=r["storage_path"],
                        status=ArtifactLifecycleStatus(r["status"]),
                        created_at=r["created_at"],
                        created_timestamp=r["created_timestamp"],
                        expires_at=r["expires_at"],
                        expires_timestamp=r["expires_timestamp"],
                    ))
                return results
            finally:
                conn.close()

    def get_available_artifacts(self) -> List[ArtifactRecord]:
        """Fetch all AVAILABLE artifacts for startup disk reconciliation."""
        with self._lock:
            conn = self._get_connection()
            try:
                cursor = conn.execute("""
                    SELECT * FROM artifacts WHERE status = ?;
                """, (ArtifactLifecycleStatus.AVAILABLE.value,))
                rows = cursor.fetchall()
                return [
                    ArtifactRecord(
                        artifact_id=r["artifact_id"],
                        build_id=r["build_id"],
                        filename=r["filename"],
                        size_bytes=r["size_bytes"],
                        sha256=r["sha256"],
                        storage_path=r["storage_path"],
                        status=ArtifactLifecycleStatus(r["status"]),
                        created_at=r["created_at"],
                        created_timestamp=r["created_timestamp"],
                        expires_at=r["expires_at"],
                        expires_timestamp=r["expires_timestamp"],
                    )
                    for r in rows
                ]
            finally:
                conn.close()

    def recover_interrupted_builds(self, finished_at_iso: str, finished_timestamp: float) -> int:
        """
        On startup, mark any builds that were left in ACCEPTED or RUNNING
        prior to server restart as FAILED (ADR-007).
        """
        with self._lock:
            conn = self._get_connection()
            try:
                cursor = conn.execute("""
                    UPDATE builds SET
                        status = ?,
                        finished_at = ?,
                        finished_timestamp = ?,
                        error = 'Build interrupted: Cloud build server was restarted before completion.',
                        error_category = 'SERVER_RESTARTED'
                    WHERE status IN ('ACCEPTED', 'RUNNING');
                """, (BuildStatus.FAILED.value, finished_at_iso, finished_timestamp))
                return cursor.rowcount
            finally:
                conn.close()

    def get_counts(self) -> Dict[str, int]:
        with self._lock:
            conn = self._get_connection()
            try:
                cursor = conn.execute("""
                    SELECT 
                        SUM(CASE WHEN status = 'RUNNING' THEN 1 ELSE 0 END) as active,
                        SUM(CASE WHEN status = 'ACCEPTED' THEN 1 ELSE 0 END) as queued,
                        COUNT(*) as total
                    FROM builds;
                """)
                row = cursor.fetchone()
                return {
                    "active_builds": row["active"] or 0,
                    "queued_builds": row["queued"] or 0,
                    "total_tracked_builds": row["total"] or 0,
                }
            finally:
                conn.close()
