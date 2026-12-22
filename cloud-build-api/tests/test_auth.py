"""
Security & Authentication Test Suite — AL-11 (Workstream C)
Validates Bearer token and X-API-Key authorization, timing-safe checks,
public health exemption, and unauthorized 401 error envelopes.
"""
import os
import pytest
from fastapi.testclient import TestClient
from src.main import app, state_mgr
from src.models import BuildStatus, ArtifactMetadata, ArtifactLifecycleStatus


@pytest.fixture
def auth_env(monkeypatch):
    """Sets a deterministic NOMAD_AUTH_TOKEN for testing."""
    test_secret = "nomad_sec_test_token_998877"
    monkeypatch.setenv("NOMAD_AUTH_TOKEN", test_secret)
    return test_secret


@pytest.fixture
def client():
    return TestClient(app)


def test_health_endpoint_remains_public_with_auth_configured(auth_env, client):
    """Health check endpoint must be publicly accessible without credentials."""
    res = client.get("/health")
    assert res.status_code == 200
    data = res.json()
    assert data["status"] == "healthy"
    assert "version" in data


def test_create_build_unauthorized_when_token_missing(auth_env, client):
    """Build submission without auth header must return 401 UNAUTHORIZED."""
    payload = {
        "project_name": "AuthTestApp",
        "package_name": "com.nomad.authtest",
        "files": {"MainActivity.kt": "package com.nomad.authtest"}
    }
    res = client.post("/api/v1/builds", json=payload)
    assert res.status_code == 401
    err = res.json()["error"]
    assert err["code"] == "UNAUTHORIZED"
    assert "WWW-Authenticate" in res.headers


def test_create_build_unauthorized_with_invalid_token(auth_env, client):
    """Build submission with incorrect token must return 401 UNAUTHORIZED."""
    payload = {
        "project_name": "AuthTestApp",
        "package_name": "com.nomad.authtest",
        "files": {"MainActivity.kt": "package com.nomad.authtest"}
    }
    res = client.post(
        "/api/v1/builds",
        json=payload,
        headers={"Authorization": "Bearer wrong_invalid_secret"}
    )
    assert res.status_code == 401
    assert res.json()["error"]["code"] == "UNAUTHORIZED"


def test_create_build_authorized_with_bearer_token(auth_env, client):
    """Build submission with valid Bearer token succeeds with HTTP 202."""
    payload = {
        "project_name": "AuthTestApp",
        "package_name": "com.nomad.authtest",
        "files": {"MainActivity.kt": "package com.nomad.authtest"}
    }
    res = client.post(
        "/api/v1/builds",
        json=payload,
        headers={"Authorization": f"Bearer {auth_env}"}
    )
    assert res.status_code == 202
    assert res.json()["status"] == "ACCEPTED"
    assert res.json()["build_id"].startswith("bld_")


def test_create_build_authorized_with_x_api_key_header(auth_env, client):
    """Build submission with valid X-API-Key header succeeds with HTTP 202."""
    payload = {
        "project_name": "ApiKeyApp",
        "package_name": "com.nomad.apikey",
        "files": {"MainActivity.kt": "package com.nomad.apikey"}
    }
    res = client.post(
        "/api/v1/builds",
        json=payload,
        headers={"X-API-Key": auth_env}
    )
    assert res.status_code == 202
    assert res.json()["status"] == "ACCEPTED"


def test_get_status_requires_auth(auth_env, client):
    """Build status polling requires valid authorization."""
    # 1. Unauthenticated -> 401
    res = client.get("/api/v1/builds/bld_test123")
    assert res.status_code == 401

    # 2. Authenticated -> 404 (non-existent ID)
    res_auth = client.get(
        "/api/v1/builds/bld_test123",
        headers={"Authorization": f"Bearer {auth_env}"}
    )
    assert res_auth.status_code == 404


def test_download_artifact_requires_auth(auth_env, client):
    """Artifact download requires valid authorization."""
    # 1. Unauthenticated -> 401
    res = client.get("/api/v1/builds/bld_test123/artifact")
    assert res.status_code == 401

    # 2. Authenticated -> 404 (non-existent build)
    res_auth = client.get(
        "/api/v1/builds/bld_test123/artifact",
        headers={"Authorization": f"Bearer {auth_env}"}
    )
    assert res_auth.status_code == 404
