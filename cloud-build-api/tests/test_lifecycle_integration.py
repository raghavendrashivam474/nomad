"""
AL-7 Integration and Lifecycle Test Suite (ADR-006, ADR-007).
Validates restart recovery, restart persistence, disk reconciliation,
lifecycle HTTP status mappings, checksum verification, and janitor pruning.
"""
import os
import time
import hashlib
import tempfile
import pytest
from fastapi.testclient import TestClient

import src.main as main_module
from src.main import app
from src.store import BuildStore, ArtifactRecord, ArtifactLifecycleStatus
from src.state import BuildStateManager, BuildRecord
from src.executor import BuildExecutor
from src.models import BuildStatus, ArtifactMetadata


@pytest.fixture
def test_env():
    """Sets up an isolated SQLite DB and workspace directories for test runs."""
    with tempfile.TemporaryDirectory() as td:
        db_path = os.path.join(td, "nomad_builds.db")
        artifacts_dir = os.path.join(td, "artifacts")
        scratch_dir = os.path.join(td, "scratch")
        outputs_dir = os.path.join(td, "outputs")
        
        os.makedirs(artifacts_dir, exist_ok=True)
        os.makedirs(scratch_dir, exist_ok=True)
        os.makedirs(outputs_dir, exist_ok=True)
        
        manager = BuildStateManager(
            db_path=db_path,
            max_records=50,
            max_active=2,
            max_in_flight=4,
        )
        mock_executor = BuildExecutor(
            state_manager=manager,
            worker_script_path=main_module.WORKER_SCRIPT,
            template_dir=main_module.TEMPLATE_DIR,
            wrapper_dir=main_module.WRAPPER_DIR,
            scratch_root=scratch_dir,
            output_root=outputs_dir,
            artifacts_root=artifacts_dir,
            max_active_workers=2,
            artifact_ttl_seconds=3600.0,
        )
        
        orig_state_mgr = main_module.state_mgr
        orig_executor = main_module.executor
        
        main_module.state_mgr = manager
        main_module.executor = mock_executor
        
        client = TestClient(app)
        
        yield {
            "client": client,
            "manager": manager,
            "executor": mock_executor,
            "db_path": db_path,
            "artifacts_dir": artifacts_dir,
            "scratch_dir": scratch_dir,
            "outputs_dir": outputs_dir,
        }
        
        manager.store.close()
        main_module.state_mgr = orig_state_mgr
        main_module.executor = orig_executor


def test_e2e_persistence_across_restart(test_env):
    """Verify build artifact is persisted in SQLite + disk, and retrievable after server restart."""
    env = test_env
    client = env["client"]
    db_path = env["db_path"]
    artifacts_dir = env["artifacts_dir"]
    
    # 1. Admit a build
    build_id = "bld_restart_test_01"
    created_iso = "2026-03-30T12:00:00Z"
    rec = BuildRecord(
        build_id=build_id,
        status=BuildStatus.ACCEPTED,
        project_name="RestartApp",
        package_name="com.nomad.restart",
        version_code=1,
        version_name="1.0.0",
        timeout_seconds=60,
        clean_workspace=True,
        created_at=created_iso,
    )
    env["manager"].try_admit_build(rec)
    
    # 2. Complete the build with a real artifact file on disk
    content = b"Binary payload of compiled APK for restart persistence verification."
    sha256_expected = hashlib.sha256(content).hexdigest()
    
    build_art_dir = os.path.join(artifacts_dir, build_id)
    os.makedirs(build_art_dir, exist_ok=True)
    apk_disk_path = os.path.join(build_art_dir, "app-release.apk")
    with open(apk_disk_path, "wb") as f:
        f.write(content)
        
    finished_iso = "2026-03-30T12:01:30Z"
    art_meta = ArtifactMetadata(
        artifact_id=f"art_{build_id[4:]}",
        filename="app-release.apk",
        size_bytes=len(content),
        sha256=sha256_expected,
        path=apk_disk_path,
        status=ArtifactLifecycleStatus.AVAILABLE,
    )
    env["manager"].mark_finished(
        build_id=build_id,
        status=BuildStatus.SUCCEEDED,
        finished_at_iso=finished_iso,
        duration=90.0,
        artifact=art_meta,
        artifact_path=apk_disk_path,
    )
    
    # 3. Simulate Server Restart: Instantiate new StateManager and Executor from the same DB
    env["manager"].store.close()
    
    restarted_manager = BuildStateManager(
        db_path=db_path,
        max_records=50,
        max_active=2,
        max_in_flight=4,
    )
    restarted_executor = BuildExecutor(
        state_manager=restarted_manager,
        worker_script_path=main_module.WORKER_SCRIPT,
        template_dir=main_module.TEMPLATE_DIR,
        wrapper_dir=main_module.WRAPPER_DIR,
        scratch_root=env["scratch_dir"],
        output_root=env["outputs_dir"],
        artifacts_root=artifacts_dir,
    )
    main_module.state_mgr = restarted_manager
    main_module.executor = restarted_executor
    restart_client = TestClient(app)
    
    # 4. Check status from restarted server
    status_resp = restart_client.get(f"/api/v1/builds/{build_id}")
    assert status_resp.status_code == 200
    status_data = status_resp.json()
    assert status_data["build_id"] == build_id
    assert status_data["status"] == "SUCCEEDED"
    assert status_data["artifact"]["filename"] == "app-release.apk"
    assert status_data["artifact"]["sha256"] == sha256_expected
    assert status_data["artifact"]["size_bytes"] == len(content)
    assert status_data["artifact_expired"] is False
    assert status_data["artifact_lifecycle_status"] == "AVAILABLE"
    assert status_data["artifact_download_url"].endswith(f"/api/v1/builds/{build_id}/artifact")
    
    # 5. Download artifact from restarted server and verify byte-for-byte stream & headers
    download_resp = restart_client.get(f"/api/v1/builds/{build_id}/artifact")
    assert download_resp.status_code == 200
    assert download_resp.content == content
    assert download_resp.headers.get("X-Checksum-SHA256") == sha256_expected
    assert "application/vnd.android.package-archive" in download_resp.headers.get("content-type", "")
    
    restarted_manager.store.close()


def test_server_restart_in_flight_recovery(test_env):
    """Verify in-flight ACCEPTED and RUNNING builds transition to FAILED on server startup recovery."""
    env = test_env
    manager = env["manager"]
    db_path = env["db_path"]
    
    # Create build 1 (ACCEPTED / queued)
    b1_id = "bld_in_flight_1"
    rec1 = BuildRecord(
        build_id=b1_id,
        status=BuildStatus.ACCEPTED,
        project_name="InFlight1",
        package_name="com.test.inflight1",
        version_code=1,
        version_name="1.0",
        timeout_seconds=300,
        clean_workspace=True,
        created_at="2026-03-30T12:00:00Z"
    )
    manager.try_admit_build(rec1)
    
    # Create build 2 (RUNNING)
    b2_id = "bld_in_flight_2"
    rec2 = BuildRecord(
        build_id=b2_id,
        status=BuildStatus.ACCEPTED,
        project_name="InFlight2",
        package_name="com.test.inflight2",
        version_code=1,
        version_name="1.0",
        timeout_seconds=300,
        clean_workspace=True,
        created_at="2026-03-30T12:00:00Z"
    )
    manager.try_admit_build(rec2)
    manager.mark_running(b2_id, "2026-03-30T12:00:05Z", env["scratch_dir"], env["outputs_dir"])
    
    # Close DB and simulate server startup recovery
    manager.store.close()
    
    reopened_manager = BuildStateManager(db_path=db_path, max_records=50, max_active=2, max_in_flight=4)
    reopened_executor = BuildExecutor(
        state_manager=reopened_manager,
        worker_script_path=main_module.WORKER_SCRIPT,
        template_dir=main_module.TEMPLATE_DIR,
        wrapper_dir=main_module.WRAPPER_DIR,
        scratch_root=env["scratch_dir"],
        output_root=env["outputs_dir"],
        artifacts_root=env["artifacts_dir"],
    )
    reopened_executor.startup_recovery()
    
    b1_rec = reopened_manager.get_build(b1_id)
    b2_rec = reopened_manager.get_build(b2_id)
    
    assert b1_rec.status == BuildStatus.FAILED
    assert "interrupted" in b1_rec.error.lower()
    assert b1_rec.error_category == "SERVER_RESTARTED"
    
    assert b2_rec.status == BuildStatus.FAILED
    assert "interrupted" in b2_rec.error.lower()
    assert b2_rec.error_category == "SERVER_RESTARTED"
    
    reopened_manager.store.close()


def test_missing_disk_artifact_reconciliation(test_env):
    """If DB records artifact as AVAILABLE but disk file is missing, return 404 ARTIFACT_MISSING."""
    env = test_env
    client = env["client"]
    manager = env["manager"]
    
    build_id = "bld_missing_disk_art"
    rec = BuildRecord(
        build_id=build_id,
        status=BuildStatus.ACCEPTED,
        project_name="MissingDiskApp",
        package_name="com.test.missingdisk",
        version_code=1,
        version_name="1.0",
        timeout_seconds=300,
        clean_workspace=True,
        created_at="2026-03-30T12:00:00Z"
    )
    manager.try_admit_build(rec)
    
    nonexistent_path = os.path.join(env["artifacts_dir"], build_id, "vanished.apk")
    art_meta = ArtifactMetadata(
        artifact_id=f"art_{build_id[4:]}",
        filename="vanished.apk",
        size_bytes=1024,
        sha256="0" * 64,
        path=nonexistent_path,
        status=ArtifactLifecycleStatus.AVAILABLE,
    )
    manager.mark_finished(
        build_id=build_id,
        status=BuildStatus.SUCCEEDED,
        finished_at_iso="2026-03-30T12:01:00Z",
        duration=60.0,
        artifact=art_meta,
        artifact_path=nonexistent_path,
    )
    
    # Attempt download
    resp = client.get(f"/api/v1/builds/{build_id}/artifact")
    assert resp.status_code == 404
    data = resp.json()
    assert data["error"]["code"] == "ARTIFACT_MISSING"
    
    # Verify manager updated status to MISSING
    updated_rec = manager.get_build(build_id)
    assert updated_rec.artifact_status == ArtifactLifecycleStatus.MISSING


def test_ttl_expiration_lifecycle(test_env):
    """Builds with expired artifacts return 410 Gone ARTIFACT_EXPIRED."""
    env = test_env
    client = env["client"]
    manager = env["manager"]
    artifacts_dir = env["artifacts_dir"]
    
    build_id = "bld_expired_test"
    rec = BuildRecord(
        build_id=build_id,
        status=BuildStatus.ACCEPTED,
        project_name="ExpiredApp",
        package_name="com.test.expired",
        version_code=1,
        version_name="1.0",
        timeout_seconds=300,
        clean_workspace=True,
        created_at="2026-03-30T12:00:00Z"
    )
    manager.try_admit_build(rec)
    
    build_art_dir = os.path.join(artifacts_dir, build_id)
    os.makedirs(build_art_dir, exist_ok=True)
    apk_path = os.path.join(build_art_dir, "app-release.apk")
    with open(apk_path, "wb") as f:
        f.write(b"APK content that expires")
        
    art_meta = ArtifactMetadata(
        artifact_id=f"art_{build_id[4:]}",
        filename="app-release.apk",
        size_bytes=24,
        sha256="abc",
        path=apk_path,
        status=ArtifactLifecycleStatus.AVAILABLE,
    )
    manager.mark_finished(
        build_id=build_id,
        status=BuildStatus.SUCCEEDED,
        finished_at_iso="2026-03-30T12:01:00Z",
        duration=60.0,
        artifact=art_meta,
        artifact_path=apk_path,
    )
    
    # Mark artifact expired
    manager.mark_artifact_expired(build_id)
    
    resp = client.get(f"/api/v1/builds/{build_id}/artifact")
    assert resp.status_code == 410
    data = resp.json()
    assert data["error"]["code"] == "ARTIFACT_EXPIRED"


def test_download_build_not_succeeded_rejected(test_env):
    """Attempting artifact download for ACCEPTED, RUNNING, or FAILED builds yields 409 Conflict."""
    env = test_env
    client = env["client"]
    manager = env["manager"]
    
    build_id = "bld_not_ready"
    rec = BuildRecord(
        build_id=build_id,
        status=BuildStatus.ACCEPTED,
        project_name="NotReadyApp",
        package_name="com.test.notready",
        version_code=1,
        version_name="1.0",
        timeout_seconds=300,
        clean_workspace=True,
        created_at="2026-03-30T12:00:00Z"
    )
    manager.try_admit_build(rec)
    
    # 1. ACCEPTED -> 409
    resp = client.get(f"/api/v1/builds/{build_id}/artifact")
    assert resp.status_code == 409
    assert resp.json()["error"]["code"] == "BUILD_NOT_SUCCEEDED"
    
    # 2. RUNNING -> 409
    manager.mark_running(build_id, "2026-03-30T12:00:10Z", env["scratch_dir"], env["outputs_dir"])
    resp = client.get(f"/api/v1/builds/{build_id}/artifact")
    assert resp.status_code == 409
    assert resp.json()["error"]["code"] == "BUILD_NOT_SUCCEEDED"
    
    # 3. FAILED -> 409
    manager.mark_finished(
        build_id=build_id,
        status=BuildStatus.FAILED,
        finished_at_iso="2026-03-30T12:01:00Z",
        duration=50.0,
        error="Compilation failed in task :app:compileDebugKotlin",
        error_category="COMPILATION_ERROR"
    )
    resp = client.get(f"/api/v1/builds/{build_id}/artifact")
    assert resp.status_code == 409
    assert resp.json()["error"]["code"] == "BUILD_NOT_SUCCEEDED"


def test_executor_janitor_expired_pruning(test_env):
    """Verify executor retention janitor safely deletes expired disk files and transitions status."""
    env = test_env
    manager = env["manager"]
    executor = env["executor"]
    artifacts_dir = env["artifacts_dir"]
    
    build_id = "bld_janitor_sweep"
    rec = BuildRecord(
        build_id=build_id,
        status=BuildStatus.ACCEPTED,
        project_name="JanitorApp",
        package_name="com.test.janitor",
        version_code=1,
        version_name="1.0",
        timeout_seconds=300,
        clean_workspace=True,
        created_at="2026-03-30T12:00:00Z"
    )
    manager.try_admit_build(rec)
    
    build_art_dir = os.path.join(artifacts_dir, build_id)
    os.makedirs(build_art_dir, exist_ok=True)
    apk_path = os.path.join(build_art_dir, "app-release.apk")
    with open(apk_path, "wb") as f:
        f.write(b"Janitor target content")
        
    art_meta = ArtifactMetadata(
        artifact_id=f"art_{build_id[4:]}",
        filename="app-release.apk",
        size_bytes=22,
        sha256="abc",
        path=apk_path,
        status=ArtifactLifecycleStatus.AVAILABLE,
    )
    manager.mark_finished(
        build_id=build_id,
        status=BuildStatus.SUCCEEDED,
        finished_at_iso="2026-03-30T12:01:00Z",
        duration=60.0,
        artifact=art_meta,
        artifact_path=apk_path,
    )
    
    assert os.path.isfile(apk_path)
    
    # Backdate the expiration timestamp in SQLite directly
    conn = manager.store._get_connection()
    try:
        conn.execute("UPDATE artifacts SET expires_timestamp = ? WHERE build_id = ?", (time.time() - 100.0, build_id))
        conn.commit()
    finally:
        manager.store._release_connection(conn)
    
    # Run the prune cycle manually
    executor._prune_expired_artifacts()
    
    # Check that disk file was removed and lifecycle updated to EXPIRED
    assert not os.path.isfile(apk_path)
    updated_rec = manager.get_build(build_id)
    assert updated_rec.artifact_expired is True
    assert updated_rec.artifact_status == ArtifactLifecycleStatus.EXPIRED
