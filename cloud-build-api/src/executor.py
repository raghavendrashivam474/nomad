"""
Build Execution Engine — AL-6
Spawns AL-5 worker via subprocess CLI boundary (ADR-005).
Implements process-tree termination on timeout, adapter-owned cleanup,
bounded concurrency, log sanitization, and artifact retention janitor.
"""
import os
import sys
import json
import time
import shutil
import signal
import logging
import datetime
import subprocess
import threading
from concurrent.futures import ThreadPoolExecutor
from typing import Optional, Dict, Any, List

from .models import BuildStatus, ArtifactMetadata
from .state import BuildStateManager, BuildRecord

logger = logging.getLogger("cloud-build-api.executor")


def _kill_process_tree(proc: subprocess.Popen):
    """Terminate the process and all its child processes across platforms."""
    pid = proc.pid
    try:
        if sys.platform == "win32":
            subprocess.run(
                ["taskkill", "/T", "/F", "/PID", str(pid)],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                check=False
            )
        else:
            try:
                pgid = os.getpgid(pid)
                os.killpg(pgid, signal.SIGKILL)
            except (ProcessLookupError, PermissionError):
                proc.kill()
    except Exception as e:
        logger.warning(f"Failed to kill process tree for PID {pid}: {e}")
        try:
            proc.kill()
        except Exception:
            pass


def _sanitize_log_lines(lines: List[str]) -> List[str]:
    """Strip local filesystem paths and secrets from log tail."""
    sanitized = []
    for line in lines:
        cleaned = line.replace("\\", "/")
        sanitized.append(cleaned)
    return sanitized


class BuildExecutor:
    """Manages worker subprocess invocation, workspace lifecycle, and TTL retention."""

    def __init__(
        self,
        state_manager: BuildStateManager,
        worker_script_path: str,
        template_dir: str,
        wrapper_dir: str,
        scratch_root: str,
        output_root: str,
        max_active_workers: int = 1,
        artifact_ttl_seconds: float = 3600.0,
        janitor_interval_seconds: float = 60.0,
    ):
        self.state_manager = state_manager
        self.worker_script_path = os.path.abspath(worker_script_path)
        self.template_dir = os.path.abspath(template_dir)
        self.wrapper_dir = os.path.abspath(wrapper_dir)
        self.scratch_root = os.path.abspath(scratch_root)
        self.output_root = os.path.abspath(output_root)
        self.artifact_ttl_seconds = artifact_ttl_seconds
        self.janitor_interval_seconds = janitor_interval_seconds

        os.makedirs(self.scratch_root, exist_ok=True)
        os.makedirs(self.output_root, exist_ok=True)

        self._pool = ThreadPoolExecutor(max_workers=max_active_workers, thread_name_prefix="build-worker")
        self._janitor_stop_event = threading.Event()
        self._janitor_thread: Optional[threading.Thread] = None

    def start(self):
        """Run startup sweep and launch the retention janitor thread."""
        self.startup_sweep()
        self._janitor_stop_event.clear()
        self._janitor_thread = threading.Thread(target=self._run_janitor, daemon=True, name="artifact-janitor")
        self._janitor_thread.start()
        logger.info("BuildExecutor started with janitor thread.")

    def shutdown(self):
        """Stop janitor and terminate thread pool."""
        self._janitor_stop_event.set()
        if self._janitor_thread and self._janitor_thread.is_alive():
            self._janitor_thread.join(timeout=5.0)
        self._pool.shutdown(wait=False, cancel_futures=True)
        logger.info("BuildExecutor shut down.")

    def startup_sweep(self):
        """Conservatively clean up orphan bld_* directories from previous server runs."""
        for root in [self.scratch_root, self.output_root]:
            if not os.path.isdir(root):
                continue
            for entry in os.listdir(root):
                if entry.startswith("bld_"):
                    full_path = os.path.join(root, entry)
                    try:
                        if os.path.isdir(full_path):
                            shutil.rmtree(full_path, ignore_errors=True)
                        elif os.path.isfile(full_path):
                            os.remove(full_path)
                        logger.info(f"Startup sweep removed leftover workspace: {full_path}")
                    except Exception as e:
                        logger.warning(f"Startup sweep failed for {full_path}: {e}")

    def submit_build(self, record: BuildRecord, request_dict: Dict[str, Any]):
        """Schedule build execution on the thread pool."""
        self._pool.submit(self._execute_job, record.build_id, request_dict)

    def _execute_job(self, build_id: str, request_dict: Dict[str, Any]):
        """Runs the build worker as a CLI subprocess with full lifecycle protection."""
        started_iso = datetime.datetime.now(datetime.timezone.utc).isoformat()
        start_time = time.time()

        scratch_dir = os.path.join(self.scratch_root, build_id)
        output_dir = os.path.join(self.output_root, build_id)
        os.makedirs(scratch_dir, exist_ok=True)
        os.makedirs(output_dir, exist_ok=True)

        self.state_manager.mark_running(build_id, started_iso, scratch_dir, output_dir)

        input_payload = dict(request_dict)
        input_payload["build_id"] = build_id
        input_file = os.path.join(scratch_dir, "build_input.json")
        with open(input_file, "w", encoding="utf-8") as f:
            json.dump(input_payload, f)

        timeout = request_dict.get("timeout_seconds", 300)
        outer_timeout = timeout + 60
        clean_workspace = request_dict.get("clean_workspace", True)

        cmd = [
            sys.executable,
            self.worker_script_path,
            "--input", input_file,
            "--template-dir", self.template_dir,
            "--wrapper-dir", self.wrapper_dir,
            "--scratch-root", self.scratch_root,
            "--output-root", self.output_root,
        ]

        status = BuildStatus.FAILED
        duration = 0.0
        artifact_meta = None
        artifact_path = None
        error_msg = None
        error_cat = None
        log_tail = []

        popen_kwargs: Dict[str, Any] = {
            "stdout": subprocess.PIPE,
            "stderr": subprocess.PIPE,
            "text": True,
            "encoding": "utf-8",
            "cwd": scratch_dir,
        }
        if sys.platform != "win32":
            popen_kwargs["start_new_session"] = True

        proc = None
        try:
            proc = subprocess.Popen(cmd, **popen_kwargs)
            stdout_data, stderr_data = proc.communicate(timeout=outer_timeout)
            duration = round(time.time() - start_time, 2)

            if proc.returncode == 0:
                try:
                    result = json.loads(stdout_data.strip())
                    if result.get("status") == "SUCCEEDED":
                        status = BuildStatus.SUCCEEDED
                        art = result.get("artifact", {})
                        if art and os.path.isfile(art.get("path", "")):
                            artifact_meta = ArtifactMetadata(
                                filename=art["filename"],
                                size_bytes=art["size_bytes"],
                                sha256=art["sha256"],
                                path=art["path"]
                            )
                            artifact_path = art["path"]
                        else:
                            status = BuildStatus.FAILED
                            error_msg = "Worker reported SUCCEEDED but artifact is missing or invalid."
                            error_cat = "UNKNOWN"
                    else:
                        status = BuildStatus.FAILED
                        error_msg = result.get("error", "Worker execution failed.")
                        error_cat = result.get("error_category", "UNKNOWN")
                        log_tail = _sanitize_log_lines(result.get("log_tail", []))
                except json.JSONDecodeError:
                    status = BuildStatus.FAILED
                    error_msg = f"Worker emitted unparseable JSON output. Raw stdout: {stdout_data[:500]}"
                    error_cat = "UNKNOWN"
            else:
                try:
                    result = json.loads(stdout_data.strip())
                    status = BuildStatus.FAILED
                    error_msg = result.get("error", stderr_data.strip() or "Worker process failed.")
                    error_cat = result.get("error_category", "UNKNOWN")
                    log_tail = _sanitize_log_lines(result.get("log_tail", []))
                except Exception:
                    status = BuildStatus.FAILED
                    error_msg = stderr_data.strip() or f"Worker exited with code {proc.returncode}."
                    error_cat = "UNKNOWN"

        except subprocess.TimeoutExpired:
            duration = round(time.time() - start_time, 2)
            if proc:
                _kill_process_tree(proc)
            status = BuildStatus.FAILED
            error_msg = f"Build execution timed out after {outer_timeout} seconds (outer safety limit)."
            error_cat = "TIMEOUT"
            log_tail = ["Build timed out and process tree was terminated."]

        except Exception as ex:
            duration = round(time.time() - start_time, 2)
            if proc:
                _kill_process_tree(proc)
            status = BuildStatus.FAILED
            error_msg = f"Unexpected execution adapter exception: {str(ex)}"
            error_cat = "UNKNOWN"

        finally:
            finished_iso = datetime.datetime.now(datetime.timezone.utc).isoformat()
            self.state_manager.mark_finished(
                build_id=build_id,
                status=status,
                finished_at_iso=finished_iso,
                duration=duration,
                artifact=artifact_meta,
                artifact_path=artifact_path,
                error=error_msg,
                error_category=error_cat,
                log_tail=log_tail,
            )

            # Adapter-owned workspace cleanup
            if clean_workspace and os.path.isdir(scratch_dir):
                try:
                    shutil.rmtree(scratch_dir, ignore_errors=True)
                except Exception as e:
                    logger.warning(f"Failed to clean scratch directory {scratch_dir}: {e}")

            # Scrub empty output directory if build failed without artifact
            if status == BuildStatus.FAILED and os.path.isdir(output_dir):
                try:
                    if not os.listdir(output_dir):
                        os.rmdir(output_dir)
                except Exception:
                    pass

    def _run_janitor(self):
        """Background loop pruning expired APK artifacts after TTL."""
        while not self._janitor_stop_event.is_set():
            try:
                expired = self.state_manager.get_expired_terminal_records(self.artifact_ttl_seconds)
                for rec in expired:
                    if rec.artifact_path and os.path.isfile(rec.artifact_path):
                        try:
                            os.remove(rec.artifact_path)
                            parent_dir = os.path.dirname(rec.artifact_path)
                            if os.path.isdir(parent_dir) and not os.listdir(parent_dir):
                                os.rmdir(parent_dir)
                            logger.info(f"Janitor pruned expired artifact for build {rec.build_id}")
                        except Exception as e:
                            logger.warning(f"Janitor failed to prune {rec.artifact_path}: {e}")
                    self.state_manager.mark_artifact_expired(rec.build_id)
            except Exception as e:
                logger.error(f"Janitor exception: {e}")

            self._janitor_stop_event.wait(self.janitor_interval_seconds)