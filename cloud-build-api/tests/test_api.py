"""
Integration tests for AL-6 FastAPI endpoints.
Tests status codes, lifecycle honesty, artifact downloads, and error envelopes.
"""
import os
import tempfile
import pytest
from fastapi.testclient import TestClient

from src.main import app, state_mgr, executor
from src.models import BuildStatus, ArtifactMetadata
from src.state import BuildRecord


@pytest.fixture
def client():
    return TestClient(app)


def test_health_endpoint(client):
    response = client.get("/health")
    assert response.status_code == 200
    data = response.json()
    assert data["status"] == "healthy"
    assert data["version"] == "1.0.0-AL6"
    assert "active_builds" in data
    assert "queued_builds" in data
    assert "total_tracked_builds" in data


def test_create_build_success(client):
    payload = {
        "project_name": "TestNomadApp",
        "package_name": "com.nomad.testapp",
        "version_code": 1,
        "version_name": "1.0.0",
        "files": {
            "java/com/nomad/testapp/MainActivity.kt": "package com.nomad.testapp\nclass MainActivity"
        },
        "timeout_seconds": 60,
        "clean_workspace": True
    }
    response = client.post("/api/v1/builds", json=payload)
    assert response.status_code == 202
    data = response.json()
    assert data["build_id"].startswith("bld_")
    assert data["status"] == "ACCEPTED"
    assert "created_at" in data
    assert data["poll_url"].endswith(f"/api/v1/builds/{data['build_id']}")


def test_create_build_validation_error_envelope(client):
    bad_payload = {
        "project_name": "Bad Name With Spaces!",
        "package_name": "not_a_valid_package",
    }
    response = client.post("/api/v1/builds", json=bad_payload)
    assert response.status_code == 422
    data = response.json()
    assert "error" in data
    assert data["error"]["code"] == "VALIDATION_ERROR"
    assert "project_name" in data["error"]["message"]


def test_create_build_path_traversal_rejection(client):
    bad_payload = {
        "project_name": "NomadApp",
        "package_name": "com.nomad.app",
        "files": {
            "../etc/passwd": "malicious content"
        }
    }
    response = client.post("/api/v1/builds", json=bad_payload)
    assert response.status_code == 422
    data = response.json()
    assert data["error"]["code"] == "VALIDATION_ERROR"
    assert "Path traversal sequence rejected" in data["error"]["message"]


def test_get_build_status_not_found(client):
    response = client.get("/api/v1/builds/bld_nonexistent999")
    assert response.status_code == 404
    data = response.json()
    assert data["error"]["code"] == "BUILD_NOT_FOUND"


def test_get_build_status_success(client):
    # Pre-register a finished build in state manager
    build_id = "bld_statustest1"
    rec = BuildRecord(
        build_id=build_id,
        status=BuildStatus.ACCEPTED,
        project_name="TestApp",
        package_name="com.test.app",
        version_code=1,
        version_name="1.0",
        timeout_seconds=300,
        clean_workspace=True,
        created_at="2025-01-01T00:00:00Z"
    )
    state_mgr.try_admit_build(rec)
    art = ArtifactMetadata(filename="app-debug.apk", size_bytes=2048, sha256="deadbeef1234")
    state_mgr.mark_finished(
        build_id,
        BuildStatus.SUCCEEDED,
        "2025-01-01T00:01:00Z",
        45.2,
        artifact=art,
        artifact_path="/tmp/fake.apk"
    )

    response = client.get(f"/api/v1/builds/{build_id}")
    assert response.status_code == 200
    data = response.json()
    assert data["build_id"] == build_id
    assert data["status"] == "SUCCEEDED"
    assert data["duration_seconds"] == 45.2
    assert data["artifact"]["filename"] == "app-debug.apk"
    assert data["artifact"]["sha256"] == "deadbeef1234"
    assert data["artifact_download_url"].endswith(f"/api/v1/builds/{build_id}/artifact")


def test_download_artifact_lifecycle_states(client):
    # 1. Unknown build -> 404
    res = client.get("/api/v1/builds/bld_unknown/artifact")
    assert res.status_code == 404
    assert res.json()["error"]["code"] == "BUILD_NOT_FOUND"

    # 2. Build not succeeded (FAILED) -> 409
    failed_id = "bld_failed_art"
    rec_f = BuildRecord(
        build_id=failed_id,
        status=BuildStatus.ACCEPTED,
        project_name="FailedApp",
        package_name="com.failed.app",
        version_code=1,
        version_name="1.0",
        timeout_seconds=300,
        clean_workspace=True,
        created_at="2025-01-01T00:00:00Z"
    )
    state_mgr.try_admit_build(rec_f)
    state_mgr.mark_finished(failed_id, BuildStatus.FAILED, "2025-01-01T00:01:00Z", 5.0, error="Compilation error")

    res = client.get(f"/api/v1/builds/{failed_id}/artifact")
    assert res.status_code == 409
    assert res.json()["error"]["code"] == "BUILD_NOT_SUCCEEDED"

    # 3. Build succeeded but file physically missing -> 404 ARTIFACT_MISSING
    missing_id = "bld_missing_art"
    rec_m = BuildRecord(
        build_id=missing_id,
        status=BuildStatus.ACCEPTED,
        project_name="MissingApp",
        package_name="com.missing.app",
        version_code=1,
        version_name="1.0",
        timeout_seconds=300,
        clean_workspace=True,
        created_at="2025-01-01T00:00:00Z"
    )
    state_mgr.try_admit_build(rec_m)
    state_mgr.mark_finished(
        missing_id,
        BuildStatus.SUCCEEDED,
        "2025-01-01T00:01:00Z",
        10.0,
        artifact=ArtifactMetadata(filename="app-debug.apk", size_bytes=100, sha256="abc"),
        artifact_path="/tmp/nonexistent_apk_12345.apk"
    )

    res = client.get(f"/api/v1/builds/{missing_id}/artifact")
    assert res.status_code == 404
    assert res.json()["error"]["code"] == "ARTIFACT_MISSING"

    # 4. Build succeeded and artifact expired -> 410 ARTIFACT_EXPIRED
    state_mgr.mark_artifact_expired(missing_id)
    res = client.get(f"/api/v1/builds/{missing_id}/artifact")
    assert res.status_code == 410
    assert res.json()["error"]["code"] == "ARTIFACT_EXPIRED"

    # 5. Build succeeded with real file -> 200 with checksum header
    with tempfile.NamedTemporaryFile(suffix=".apk", delete=False) as tf:
        tf.write(b"PK_FAKE_APK_CONTENT")
        apk_path = tf.name

    try:
        ok_id = "bld_ok_art"
        rec_ok = BuildRecord(
            build_id=ok_id,
            status=BuildStatus.ACCEPTED,
            project_name="OkApp",
            package_name="com.ok.app",
            version_code=1,
            version_name="1.0",
            timeout_seconds=300,
            clean_workspace=True,
            created_at="2025-01-01T00:00:00Z"
        )
        state_mgr.try_admit_build(rec_ok)
        state_mgr.mark_finished(
            ok_id,
            BuildStatus.SUCCEEDED,
            "2025-01-01T00:01:00Z",
            12.0,
            artifact=ArtifactMetadata(filename="ok-app.apk", size_bytes=19, sha256="fake_sha_value"),
            artifact_path=apk_path
        )

        res = client.get(f"/api/v1/builds/{ok_id}/artifact")
        assert res.status_code == 200
        assert res.content == b"PK_FAKE_APK_CONTENT"
        assert res.headers.get("X-Checksum-SHA256") == "fake_sha_value"
        assert "application/vnd.android.package-archive" in res.headers.get("content-type", "")
    finally:
        if os.path.isfile(apk_path):
            os.remove(apk_path)