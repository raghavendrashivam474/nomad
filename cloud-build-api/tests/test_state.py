"""
Unit tests for AL-6 in-memory state manager and atomic admission control.
"""
import time
from src.models import BuildStatus, ArtifactMetadata
from src.state import BuildStateManager, BuildRecord


def _make_record(build_id: str, status: BuildStatus = BuildStatus.ACCEPTED) -> BuildRecord:
    return BuildRecord(
        build_id=build_id,
        status=status,
        project_name="TestApp",
        package_name="com.test.app",
        version_code=1,
        version_name="1.0",
        timeout_seconds=300,
        clean_workspace=True,
        created_at="2025-01-01T00:00:00Z"
    )


def test_admission_control_bounds():
    mgr = BuildStateManager(max_records=10, max_active=1, max_in_flight=4)

    # Admit 4 in-flight builds
    for i in range(4):
        rec = _make_record(f"bld_{i}")
        admitted, reason = mgr.try_admit_build(rec)
        assert admitted is True
        assert reason == ""

    # 5th build must be rejected with capacity message
    rec5 = _make_record("bld_overflow")
    admitted, reason = mgr.try_admit_build(rec5)
    assert admitted is False
    assert "capacity reached" in reason.lower()

    # Complete one build
    mgr.mark_finished("bld_0", BuildStatus.SUCCEEDED, "2025-01-01T00:01:00Z", 10.0)

    # Now 5th build can be admitted
    admitted, reason = mgr.try_admit_build(rec5)
    assert admitted is True


def test_state_lifecycle_transitions():
    mgr = BuildStateManager()
    rec = _make_record("bld_test1")
    mgr.try_admit_build(rec)

    assert mgr.get_build("bld_test1").status == BuildStatus.ACCEPTED

    mgr.mark_running("bld_test1", "2025-01-01T00:00:05Z", "/tmp/scratch", "/tmp/out")
    running = mgr.get_build("bld_test1")
    assert running.status == BuildStatus.RUNNING
    assert running.started_at == "2025-01-01T00:00:05Z"
    assert running.scratch_dir == "/tmp/scratch"

    art = ArtifactMetadata(filename="app-debug.apk", size_bytes=1024, sha256="abc123sha")
    mgr.mark_finished("bld_test1", BuildStatus.SUCCEEDED, "2025-01-01T00:01:00Z", 55.0, artifact=art, artifact_path="/tmp/out/app-debug.apk")
    finished = mgr.get_build("bld_test1")
    assert finished.status == BuildStatus.SUCCEEDED
    assert finished.duration_seconds == 55.0
    assert finished.artifact.filename == "app-debug.apk"
    assert finished.artifact_path == "/tmp/out/app-debug.apk"


def test_fifo_eviction():
    mgr = BuildStateManager(max_records=3, max_active=1, max_in_flight=10)

    # Add 3 records and mark terminal
    for i in range(3):
        rec = _make_record(f"bld_{i}")
        mgr.try_admit_build(rec)
        mgr.mark_finished(f"bld_{i}", BuildStatus.SUCCEEDED, "2025-01-01T00:01:00Z", 1.0)

    assert len(mgr.get_counts()["total_tracked_builds"]) if isinstance(mgr.get_counts()["total_tracked_builds"], list) else mgr.get_counts()["total_tracked_builds"] == 3

    # Add 4th record -> bld_0 should be evicted
    rec4 = _make_record("bld_new")
    mgr.try_admit_build(rec4)

    assert mgr.get_build("bld_0") is None
    assert mgr.get_build("bld_new") is not None


def test_expired_terminal_records():
    mgr = BuildStateManager()
    rec = _make_record("bld_exp")
    mgr.try_admit_build(rec)
    mgr.mark_finished("bld_exp", BuildStatus.SUCCEEDED, "2025-01-01T00:01:00Z", 1.0)

    # Force finished timestamp to 100 seconds ago
    rec_obj = mgr.get_build("bld_exp")
    rec_obj.finished_timestamp = time.time() - 100

    expired = mgr.get_expired_terminal_records(ttl_seconds=50)
    assert len(expired) == 1
    assert expired[0].build_id == "bld_exp"

    mgr.mark_artifact_expired("bld_exp")
    assert len(mgr.get_expired_terminal_records(ttl_seconds=50)) == 0