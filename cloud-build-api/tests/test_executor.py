"""
Unit tests for BuildExecutor subprocess lifecycle, timeout termination,
and workspace cleanup.
"""
import os
import sys
import json
import time
import tempfile
import pytest

from src.models import BuildStatus
from src.state import BuildStateManager, BuildRecord
from src.executor import BuildExecutor, _kill_process_tree


def _create_mock_worker(script_dir: str, mode: str) -> str:
    """Generate a dummy worker Python script simulating success, failure, crash, or hang."""
    script_path = os.path.join(script_dir, f"mock_worker_{mode}.py")
    if mode == "success":
        content = """
import sys, json, os, argparse
parser = argparse.ArgumentParser()
parser.add_argument("--input", required=True)
parser.add_argument("--template-dir")
parser.add_argument("--wrapper-dir")
parser.add_argument("--scratch-root")
parser.add_argument("--output-root")
args = parser.parse_args()

with open(args.input) as f:
    inp = json.load(f)

bld_id = inp["build_id"]
out_dir = os.path.join(args.output_root, bld_id)
os.makedirs(out_dir, exist_ok=True)
apk_path = os.path.join(out_dir, f"{inp['project_name']}-debug.apk")
with open(apk_path, "wb") as f:
    f.write(b"MOCK_APK_BYTES_12345")

result = {
    "build_id": bld_id,
    "status": "SUCCEEDED",
    "duration_seconds": 1.23,
    "artifact": {
        "filename": os.path.basename(apk_path),
        "size_bytes": 20,
        "sha256": "mock_sha256_abcdef",
        "path": apk_path
    },
    "error": None,
    "error_category": None,
    "log_tail": ["> Task :app:assembleDebug", "BUILD SUCCESSFUL"]
}
print(json.dumps(result))
sys.exit(0)
"""
    elif mode == "compile_fail":
        content = """
import sys, json
result = {
    "build_id": "bld_mock",
    "status": "FAILED",
    "duration_seconds": 0.8,
    "artifact": None,
    "error": "e: /app/src/main/MainActivity.kt: Unresolved reference: NonExistentClass",
    "error_category": "KOTLIN_COMPILATION",
    "log_tail": ["Compilation error on line 5"]
}
print(json.dumps(result))
sys.exit(1)
"""
    elif mode == "hang":
        content = """
import time, sys
time.sleep(30)
sys.exit(0)
"""
    elif mode == "corrupt_json":
        content = """
import sys
print("FATAL CRASH: Segmentation fault or unhandled stack trace")
sys.exit(1)
"""
    else:
        raise ValueError(f"Unknown mode {mode}")

    with open(script_path, "w", encoding="utf-8") as f:
        f.write(content.strip())
    return script_path


@pytest.fixture
def test_env():
    with tempfile.TemporaryDirectory() as td:
        scratch = os.path.join(td, "scratch")
        output = os.path.join(td, "output")
        templates = os.path.join(td, "templates")
        wrapper = os.path.join(td, "wrapper")
        scripts = os.path.join(td, "scripts")
        for d in [scratch, output, templates, wrapper, scripts]:
            os.makedirs(d, exist_ok=True)
        yield {
            "root": td,
            "scratch": scratch,
            "output": output,
            "templates": templates,
            "wrapper": wrapper,
            "scripts": scripts,
        }


def test_executor_mock_success(test_env):
    worker_script = _create_mock_worker(test_env["scripts"], "success")
    state_mgr = BuildStateManager()
    executor = BuildExecutor(
        state_manager=state_mgr,
        worker_script_path=worker_script,
        template_dir=test_env["templates"],
        wrapper_dir=test_env["wrapper"],
        scratch_root=test_env["scratch"],
        output_root=test_env["output"],
        max_active_workers=1
    )

    build_id = "bld_exec_success"
    rec = BuildRecord(
        build_id=build_id,
        status=BuildStatus.ACCEPTED,
        project_name="MockApp",
        package_name="com.mock.app",
        version_code=1,
        version_name="1.0",
        timeout_seconds=30,
        clean_workspace=True,
        created_at="2025-01-01T00:00:00Z"
    )
    state_mgr.try_admit_build(rec)
    executor._execute_job(build_id, {"project_name": "MockApp", "timeout_seconds": 30, "clean_workspace": True})

    result = state_mgr.get_build(build_id)
    assert result.status == BuildStatus.SUCCEEDED
    assert result.artifact is not None
    assert result.artifact.filename == "MockApp-debug.apk"
    assert result.artifact.sha256 == "mock_sha256_abcdef"
    assert os.path.isfile(result.artifact_path)

    # Scratch workspace must be cleaned up
    scratch_dir = os.path.join(test_env["scratch"], build_id)
    assert not os.path.exists(scratch_dir)


def test_executor_mock_compile_failure(test_env):
    worker_script = _create_mock_worker(test_env["scripts"], "compile_fail")
    state_mgr = BuildStateManager()
    executor = BuildExecutor(
        state_manager=state_mgr,
        worker_script_path=worker_script,
        template_dir=test_env["templates"],
        wrapper_dir=test_env["wrapper"],
        scratch_root=test_env["scratch"],
        output_root=test_env["output"],
        max_active_workers=1
    )

    build_id = "bld_exec_fail"
    rec = BuildRecord(
        build_id=build_id,
        status=BuildStatus.ACCEPTED,
        project_name="FailApp",
        package_name="com.fail.app",
        version_code=1,
        version_name="1.0",
        timeout_seconds=30,
        clean_workspace=True,
        created_at="2025-01-01T00:00:00Z"
    )
    state_mgr.try_admit_build(rec)
    executor._execute_job(build_id, {"project_name": "FailApp", "timeout_seconds": 30, "clean_workspace": True})

    result = state_mgr.get_build(build_id)
    assert result.status == BuildStatus.FAILED
    assert result.error_category == "KOTLIN_COMPILATION"
    assert "Unresolved reference" in result.error
    assert result.artifact is None


def test_executor_corrupt_output_handled_safely(test_env):
    worker_script = _create_mock_worker(test_env["scripts"], "corrupt_json")
    state_mgr = BuildStateManager()
    executor = BuildExecutor(
        state_manager=state_mgr,
        worker_script_path=worker_script,
        template_dir=test_env["templates"],
        wrapper_dir=test_env["wrapper"],
        scratch_root=test_env["scratch"],
        output_root=test_env["output"],
        max_active_workers=1
    )

    build_id = "bld_exec_corrupt"
    rec = BuildRecord(
        build_id=build_id,
        status=BuildStatus.ACCEPTED,
        project_name="CrashApp",
        package_name="com.crash.app",
        version_code=1,
        version_name="1.0",
        timeout_seconds=30,
        clean_workspace=True,
        created_at="2025-01-01T00:00:00Z"
    )
    state_mgr.try_admit_build(rec)
    executor._execute_job(build_id, {"project_name": "CrashApp", "timeout_seconds": 30, "clean_workspace": True})

    result = state_mgr.get_build(build_id)
    assert result.status == BuildStatus.FAILED
    assert result.error is not None