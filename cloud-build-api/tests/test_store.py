"""
Unit tests for SQLite Persistence Engine (AL-7 BuildStore).
Validates WAL mode, crash recovery, transaction atomicity, and artifact lifecycle queries.
"""
import os
import time
import sqlite3
import tempfile
import pytest
from src.models import BuildStatus
from src.store import BuildStore, ArtifactRecord, ArtifactLifecycleStatus


@pytest.fixture
def temp_db():
    with tempfile.TemporaryDirectory() as td:
        db_path = os.path.join(td, "test_nomad_builds.db")
        store = BuildStore(db_path)
        yield store, db_path


def test_sqlite_pragmas_and_wal_mode(temp_db):
    store, db_path = temp_db
    conn = sqlite3.connect(db_path)
    try:
        cursor = conn.execute("PRAGMA journal_mode;")
        mode = cursor.fetchone()[0]
        assert mode.lower() == "wal"
    finally:
        conn.close()


def test_admission_and_capacity_limits(temp_db):
    store, _ = temp_db
    # Admit 4 builds (max_in_flight = 4)
    for i in range(4):
        admitted, reason = store.try_admit_build(
            build_id=f"bld_{i}",
            project_name=f"App_{i}",
            package_name=f"com.test.app{i}",
            version_code=1,
            version_name="1.0",
            timeout_seconds=300,
            clean_workspace=True,
            created_at_iso="2025-01-01T00:00:00Z",
            created_timestamp=time.time(),
            max_in_flight=4
        )
        assert admitted is True
        assert reason == ""

    # 5th build must be rejected with 503 capacity message
    admitted5, reason5 = store.try_admit_build(
        build_id="bld_overflow",
        project_name="AppOverflow",
        package_name="com.test.overflow",
        version_code=1,
        version_name="1.0",
        timeout_seconds=300,
        clean_workspace=True,
        created_at_iso="2025-01-01T00:00:00Z",
        created_timestamp=time.time(),
        max_in_flight=4
    )
    assert admitted5 is False
    assert "capacity reached" in reason5.lower()

    # Finish one build -> now capacity opens up
    store.mark_finished("bld_0", BuildStatus.SUCCEEDED, "2025-01-01T00:01:00Z", time.time(), 10.5)
    admitted_retry, _ = store.try_admit_build(
        build_id="bld_retry",
        project_name="AppRetry",
        package_name="com.test.retry",
        version_code=1,
        version_name="1.0",
        timeout_seconds=300,
        clean_workspace=True,
        created_at_iso="2025-01-01T00:00:00Z",
        created_timestamp=time.time(),
        max_in_flight=4
    )
    assert admitted_retry is True


def test_build_state_transitions_and_artifact_registration(temp_db):
    store, _ = temp_db
    bld_id = "bld_complete_flow"
    
    # 1. Admit
    store.try_admit_build(
        build_id=bld_id,
        project_name="FullFlowApp",
        package_name="com.test.fullflow",
        version_code=10,
        version_name="2.0",
        timeout_seconds=120,
        clean_workspace=True,
        created_at_iso="2025-01-01T00:00:00Z",
        created_timestamp=1000.0,
    )
    bld = store.get_build(bld_id)
    assert bld["status"] == BuildStatus.ACCEPTED.value
    assert bld["artifact"] is None

    # 2. Mark Running
    store.mark_running(bld_id, "2025-01-01T00:00:05Z", 1005.0, "/tmp/scratch", "/tmp/out")
    bld = store.get_build(bld_id)
    assert bld["status"] == BuildStatus.RUNNING.value
    assert bld["started_at"] == "2025-01-01T00:00:05Z"

    # 3. Mark Finished
    store.mark_finished(
        bld_id,
        BuildStatus.SUCCEEDED,
        "2025-01-01T00:01:00Z",
        1060.0,
        55.0,
        error=None,
        error_category=None,
        log_tail=["Line 1", "Line 2"]
    )
    bld = store.get_build(bld_id)
    assert bld["status"] == BuildStatus.SUCCEEDED.value
    assert bld["duration_seconds"] == 55.0
    assert bld["log_tail"] == ["Line 1", "Line 2"]

    # 4. Register Artifact
    art = ArtifactRecord(
        artifact_id="art_12345",
        build_id=bld_id,
        filename="FullFlowApp-debug.apk",
        size_bytes=204800,
        sha256="abc123def4567890",
        storage_path="/artifacts/bld_complete_flow/FullFlowApp-debug.apk",
        status=ArtifactLifecycleStatus.AVAILABLE,
        created_at="2025-01-01T00:01:00Z",
        created_timestamp=1060.0,
        expires_at="2025-01-01T01:01:00Z",
        expires_timestamp=4660.0,
    )
    store.register_artifact(art)

    bld = store.get_build(bld_id)
    assert bld["artifact"] is not None
    assert bld["artifact"].filename == "FullFlowApp-debug.apk"
    assert bld["artifact"].sha256 == "abc123def4567890"
    assert bld["artifact"].status == ArtifactLifecycleStatus.AVAILABLE


def test_persistence_across_store_reopen(temp_db):
    store1, db_path = temp_db
    bld_id = "bld_survive_restart"

    store1.try_admit_build(
        build_id=bld_id,
        project_name="SurviveApp",
        package_name="com.test.survive",
        version_code=1,
        version_name="1.0",
        timeout_seconds=300,
        clean_workspace=True,
        created_at_iso="2025-01-01T00:00:00Z",
        created_timestamp=time.time(),
    )
    store1.mark_finished(bld_id, BuildStatus.SUCCEEDED, "2025-01-01T00:01:00Z", time.time(), 15.0)
    art = ArtifactRecord(
        artifact_id="art_survive",
        build_id=bld_id,
        filename="survive.apk",
        size_bytes=512,
        sha256="sha_survive_123",
        storage_path="/path/to/survive.apk",
        status=ArtifactLifecycleStatus.AVAILABLE,
        created_at="2025-01-01T00:01:00Z",
        created_timestamp=100.0,
        expires_at="2025-01-01T01:01:00Z",
        expires_timestamp=3700.0,
    )
    store1.register_artifact(art)

    # Instantiate brand new store pointing to same SQLite file (simulating server restart)
    store2 = BuildStore(db_path)
    bld = store2.get_build(bld_id)
    assert bld is not None
    assert bld["status"] == BuildStatus.SUCCEEDED.value
    assert bld["artifact"] is not None
    assert bld["artifact"].filename == "survive.apk"
    assert bld["artifact"].sha256 == "sha_survive_123"


def test_recover_interrupted_builds(temp_db):
    store, _ = temp_db
    # Create one ACCEPTED, one RUNNING, one SUCCEEDED
    store.try_admit_build("bld_acc", "App1", "com.a.b", 1, "1.0", 300, True, "2025-01-01T00:00:00Z", 10.0)
    store.try_admit_build("bld_run", "App2", "com.a.c", 1, "1.0", 300, True, "2025-01-01T00:00:00Z", 20.0)
    store.mark_running("bld_run", "2025-01-01T00:00:05Z", 25.0, "/tmp/scratch", "/tmp/out")
    store.try_admit_build("bld_succ", "App3", "com.a.d", 1, "1.0", 300, True, "2025-01-01T00:00:00Z", 30.0)
    store.mark_finished("bld_succ", BuildStatus.SUCCEEDED, "2025-01-01T00:01:00Z", 35.0, 5.0)

    # Perform crash recovery
    recovered_count = store.recover_interrupted_builds("2025-01-01T00:05:00Z", 300.0)
    assert recovered_count == 2

    # bld_acc & bld_run must now be FAILED
    bld_acc = store.get_build("bld_acc")
    assert bld_acc["status"] == BuildStatus.FAILED.value
    assert bld_acc["error_category"] == "SERVER_RESTARTED"

    bld_run = store.get_build("bld_run")
    assert bld_run["status"] == BuildStatus.FAILED.value
    assert bld_run["error_category"] == "SERVER_RESTARTED"

    # bld_succ must REMAIN SUCCEEDED
    bld_succ = store.get_build("bld_succ")
    assert bld_succ["status"] == BuildStatus.SUCCEEDED.value


def test_expired_artifacts_query(temp_db):
    store, _ = temp_db
    bld_id = "bld_exp_test"
    store.try_admit_build(bld_id, "ExpApp", "com.test.exp", 1, "1.0", 300, True, "2025-01-01T00:00:00Z", 10.0)
    store.mark_finished(bld_id, BuildStatus.SUCCEEDED, "2025-01-01T00:01:00Z", 20.0, 10.0)
    
    art = ArtifactRecord(
        artifact_id="art_exp",
        build_id=bld_id,
        filename="exp.apk",
        size_bytes=100,
        sha256="sha123",
        storage_path="/path/exp.apk",
        status=ArtifactLifecycleStatus.AVAILABLE,
        created_at="2025-01-01T00:01:00Z",
        created_timestamp=20.0,
        expires_at="2025-01-01T01:01:00Z",
        expires_timestamp=3620.0,
    )
    store.register_artifact(art)

    # Before expiration time
    expired = store.get_expired_artifacts(now_timestamp=3000.0)
    assert len(expired) == 0

    # After expiration time
    expired = store.get_expired_artifacts(now_timestamp=4000.0)
    assert len(expired) == 1
    assert expired[0].build_id == bld_id

    # Update status to EXPIRED -> no longer returned
    store.update_artifact_status(bld_id, ArtifactLifecycleStatus.EXPIRED)
    assert len(store.get_expired_artifacts(now_timestamp=4000.0)) == 0
