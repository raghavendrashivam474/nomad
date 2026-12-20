"""
Nomad Cloud Build Worker CLI — AL-5
Main execution entry point.
"""
import os
import sys
import json
import time
import shutil
import argparse
import subprocess
from typing import Dict, Any

from materializer import materialize_project, MaterializationError
from verifier import find_debug_apk, verify_and_hash_apk, ArtifactVerificationError
from error_classifier import classify_build_error, BuildErrorCategory

def execute_build(
    input_data: Dict[str, Any],
    template_dir: str,
    wrapper_dir: str,
    scratch_root: str,
    output_root: str
) -> Dict[str, Any]:
    start_time = time.time()
    build_id = input_data.get("build_id", f"build-{int(start_time)}")
    timeout_sec = input_data.get("timeout_seconds", 300)
    clean_workspace = input_data.get("clean_workspace", True)
    
    workspace_dir = os.path.join(scratch_root, build_id)
    out_dir = os.path.join(output_root, build_id)
    os.makedirs(out_dir, exist_ok=True)
    
    result = {
        "build_id": build_id,
        "status": "PREPARING",
        "duration_seconds": 0.0,
        "artifact": None,
        "error": None,
        "error_category": None,
        "log_tail": ""
    }
    
    try:
        # 1. Materialize
        materialize_project(workspace_dir, template_dir, wrapper_dir, input_data)
        
        # 2. Execute Gradle
        result["status"] = "BUILDING"
        gradle_bin = os.path.join(workspace_dir, "gradlew.bat" if os.name == "nt" else "gradlew")
        if os.name != "nt":
            os.chmod(gradle_bin, 0o755)
            gradle_cmd = [gradle_bin, "--no-daemon", "assembleDebug"]
            shell_mode = False
        else:
            gradle_cmd = ["cmd.exe", "/c", gradle_bin, "--no-daemon", "assembleDebug"]
            shell_mode = False

        proc = subprocess.run(
            gradle_cmd,
            cwd=workspace_dir,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            shell=shell_mode,
            timeout=timeout_sec
        )
        
        log_output = proc.stdout or ""
        result["log_tail"] = log_output.splitlines()[-50:]
        
        if proc.returncode != 0:
            result["status"] = "FAILED"
            result["error"] = f"Gradle execution failed with exit code {proc.returncode}"
            result["error_category"] = classify_build_error(log_output)
            return result

        # 3. Verify Artifact
        result["status"] = "VERIFYING"
        apk_path = find_debug_apk(workspace_dir)
        if not apk_path:
            result["status"] = "FAILED"
            result["error"] = "Gradle succeeded but output APK was not found"
            result["error_category"] = BuildErrorCategory.UNKNOWN
            return result
        
        # Copy APK to permanent output directory
        dest_apk = os.path.join(out_dir, os.path.basename(apk_path))
        shutil.copy2(apk_path, dest_apk)
        
        artifact_meta = verify_and_hash_apk(dest_apk)
        result["status"] = "SUCCEEDED"
        result["artifact"] = artifact_meta
        
    except subprocess.TimeoutExpired:
        result["status"] = "FAILED"
        result["error"] = f"Build timed out after {timeout_sec} seconds"
        result["error_category"] = BuildErrorCategory.TIMEOUT
    except MaterializationError as me:
        result["status"] = "FAILED"
        result["error"] = f"Materialization error: {str(me)}"
        result["error_category"] = "INVALID_INPUT"
    except Exception as e:
        result["status"] = "FAILED"
        result["error"] = f"Unexpected build worker error: {str(e)}"
        result["error_category"] = BuildErrorCategory.UNKNOWN
    finally:
        result["duration_seconds"] = round(time.time() - start_time, 2)
        if clean_workspace and os.path.isdir(workspace_dir):
            shutil.rmtree(workspace_dir, ignore_errors=True)
            
    return result

def main():
    parser = argparse.ArgumentParser(description="Nomad Cloud Build Worker")
    parser.add_argument("--input", "-i", type=str, help="Path to input JSON file", required=False)
    parser.add_argument("--template-dir", type=str, default="/opt/nomad-worker/templates/android")
    parser.add_argument("--wrapper-dir", type=str, default="/opt/nomad-worker/templates/gradle_wrapper")
    parser.add_argument("--scratch-root", type=str, default="/tmp/nomad-builds")
    parser.add_argument("--output-root", type=str, default="/tmp/nomad-outputs")
    
    args = parser.parse_args()
    
    if args.input and os.path.isfile(args.input):
        with open(args.input, "r", encoding="utf-8") as f:
            input_data = json.load(f)
    else:
        # Default test input
        input_data = {
            "build_id": f"cli-test-{int(time.time())}",
            "project_name": "CloudTestApp",
            "package_name": "com.nomad.cloudtest",
            "version_code": 1,
            "version_name": "1.0.0"
        }

    res = execute_build(
        input_data=input_data,
        template_dir=os.path.abspath(args.template_dir),
        wrapper_dir=os.path.abspath(args.wrapper_dir),
        scratch_root=os.path.abspath(args.scratch_root),
        output_root=os.path.abspath(args.output_root)
    )
    
    print(json.dumps(res, indent=2))
    sys.exit(0 if res["status"] == "SUCCEEDED" else 1)

if __name__ == "__main__":
    main()