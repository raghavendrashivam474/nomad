"""
Unit tests for AL-6 Pydantic models and request validation.
"""
import pytest
from pydantic import ValidationError
from src.models import BuildRequest, BuildStatus, ArtifactMetadata


def test_build_request_defaults():
    req = BuildRequest()
    assert req.project_name == "NomadApp"
    assert req.package_name == "com.nomad.app"
    assert req.version_code == 1
    assert req.version_name == "1.0"
    assert req.files == {}
    assert req.timeout_seconds == 300
    assert req.clean_workspace is True


def test_build_request_custom_valid():
    req = BuildRequest(
        project_name="Custom_App-1",
        package_name="org.nomad.custom.app",
        version_code=42,
        version_name="2.1.0-beta+100",
        files={"java/com/app/Main.kt": "package com.app\nclass Main"},
        timeout_seconds=600,
        clean_workspace=False
    )
    assert req.project_name == "Custom_App-1"
    assert req.package_name == "org.nomad.custom.app"
    assert req.version_code == 42
    assert req.version_name == "2.1.0-beta+100"
    assert len(req.files) == 1
    assert req.timeout_seconds == 600
    assert req.clean_workspace is False


def test_reject_invalid_project_name():
    with pytest.raises(ValidationError) as exc:
        BuildRequest(project_name="Invalid Project Name with Spaces!")
    assert "project_name" in str(exc.value)


def test_reject_invalid_package_name():
    invalid_packages = [
        "singleword",
        "123.starts.with.number",
        "has space.pkg",
        ".starts.with.dot",
        "ends.with.dot.",
        "has..double.dot"
    ]
    for pkg in invalid_packages:
        with pytest.raises(ValidationError):
            BuildRequest(package_name=pkg)


def test_reject_path_traversal():
    traversal_paths = [
        "../outside.kt",
        "foo/../../escape.kt",
        "/absolute/path/file.kt",
        "\\windows\\abs\\file.kt",
        "C:/drive/letter/file.kt",
        "d:\\windows\\path.kt",
        "./current_dir.kt"
    ]
    for p in traversal_paths:
        with pytest.raises(ValidationError) as exc:
            BuildRequest(files={p: "content"})
        assert "rejected" in str(exc.value).lower()


def test_reject_empty_path():
    with pytest.raises(ValidationError):
        BuildRequest(files={"": "content"})
    with pytest.raises(ValidationError):
        BuildRequest(files={"   ": "content"})


def test_reject_too_many_files():
    files = {f"file_{i}.kt": "content" for i in range(201)}
    with pytest.raises(ValidationError) as exc:
        BuildRequest(files=files)
    assert "Too many files" in str(exc.value)


def test_reject_oversized_file():
    huge_content = "x" * (5 * 1024 * 1024 + 1)
    with pytest.raises(ValidationError) as exc:
        BuildRequest(files={"huge.kt": huge_content})
    assert "exceeds 5MB" in str(exc.value)


def test_reject_timeout_out_of_bounds():
    with pytest.raises(ValidationError):
        BuildRequest(timeout_seconds=5)  # < 10
    with pytest.raises(ValidationError):
        BuildRequest(timeout_seconds=1000)  # > 900