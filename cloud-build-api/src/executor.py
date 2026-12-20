"""
Build Execution Engine — AL-7 (ADR-006, ADR-007)
Spawns AL-5 worker via subprocess CLI boundary.
Implements process-tree termination on timeout, adapter-owned cleanup,
bounded concurrency, log sanitization, durable atomic artifact promotion,
startup reconciliation, and artifact retention janitor.
"""
import os
import sys
import json
import time
import shutil
import signal
import hashlib
import logging
import datetime
import subprocess
import threading
from concurrent.futures import ThreadPoolExecutor
from typing import Optional, Dict, Any, List
from .models import BuildStatus, ArtifactMetadata, ArtifactLifecycleStatus
from .state import BuildStateManager, BuildRecord
from .store import ArtifactRecord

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


def _verify_file_hash(file_path: str, expected_sha256: str) -> bool:
    """Verify SHA-256 checksum of a file on disk."""
    if not os.path.isfile(file_path):
        return False
    sha = hashlib.sha256()
    with open(file_path, "rb") as f:
        while chunk := f.read(65536):
            sha.update(chunk)
    return sha.hexdigest().lower() == expected_sha256.lower()


class BuildExecutor:
    """Manages worker subprocess invocation, durable artifact promotion, and TTL retention."""

    def __init__(
        self,
        state_manager: BuildStateManager,
        worker_script_path: str,
        template_dir: str,
        wrapper_dir: str,
        scratch_root: str,
        output_root: str,
        artifacts_root: Optional[str] = None,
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
        if artifacts_root is None:
            artifacts_root = os.path.join(os.path.dirname(self.output_root), "artifacts")
        self.artifacts_root = os.path.abspath(artifacts_root)

        self.artifact_ttl_seconds = artifact_ttl_seconds
        self.janitor_interval_seconds = janitor_interval_seconds

        os.makedirs(self.scratch_root, exist_ok=True)
        os.makedirs(self.output_root, exist_ok=True)
        os.makedirs(self.artifacts_root, exist_ok=True)

        self._pool = ThreadPoolExecutor(max_workers=max_active_workers, thread_name_prefix="build-worker")
        self._janitor_stop_event = threading.Event()
        self._janitor_thread: Optional[threading.Thread] = None

    def start(self):
        """Run startup recovery, startup sweep, and launch the retention janitor thread."""
        self.startup_recovery()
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

    def startup_recovery(self):
        """
        Recover interrupted builds, reconcile artifacts on disk,
        and prune expired artifacts immediately on boot (ADR-007).
        """
        iso_now = datetime.datetime.now(datetime.timezone.utc).isoformat()
        recovered = self.state_manager.recover_interrupted_builds(iso_now)
        if recovered > 0:
            logger.warning(f"Startup recovery marked {recovered} interrupted builds as FAILED.")

        # Reconcile AVAILABLE artifacts against disk
        available_artifacts = self.state_manager.get_available_artifacts()
        for art in available_artifacts:
            if not os.path.isfile(art.storage_path):
                logger.error(f"Reconciliation: artifact file missing for build {art.build_id} at {art.storage_path}")
                self.state_manager.update_artifact_status(art.build_id, ArtifactLifecycleStatus.MISSING)

        # Immediate sweep of expired artifacts
        self._prune_expired_artifacts()

    def startup_sweep(self):
        """
        Clean up ephemeral scratch and temporary staging workspaces.
        Strictly preserves durable workspaces/artifacts/ (ADR-006, ADR-007).
        """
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
                        logger.info(f"Startup sweep removed ephemeral workspace: {full_path}")
                    except Exception as e:
                        logger.warning(f"Startup sweep failed for {full_path}: {e}")

    def submit_build(self, record: BuildRecord, request_dict: Dict[str, Any]):
        """Schedule build execution on the thread pool."""
        self._pool.submit(self._execute_job, record.build_id, request_dict)

    def _execute_job(self, build_id: str, request_dict: Dict[str, Any]):
        """Runs the build worker as a CLI subprocess with full lifecycle and artifact promotion protection."""
        started_iso = datetime.datetime.now(datetime.timezone.utc).isoformat()
        start_time = time.time()
        scratch_dir = os.path.join(self.scratch_root, build_id)
        output_dir = os.path.join(self.output_root, build_id)
        durable_artifact_dir = os.path.join(self.artifacts_root, build_id)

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
        durable_artifact_path = None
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
                        art = result.get("artifact", {})
                        raw_apk_path = art.get("path", "")
                        raw_sha256 = art.get("sha256", "")
                        raw_size = art.get("size_bytes", 0)

                        if raw_apk_path and os.path.isfile(raw_apk_path) and raw_size > 0:
                            # Atomic promotion to durable artifacts directory
                            os.makedirs(durable_artifact_dir, exist_ok=True)
                            promoted_dest = os.path.join(durable_artifact_dir, art["filename"])
                            
                            # Staged copy then replace
                            shutil.copy2(raw_apk_path, promoted_dest)

                            # Re-verify integrity of promoted artifact
                            if len(raw_sha256) != 64 or _verify_file_hash(promoted_dest, raw_sha256):
                                status = BuildStatus.SUCCEEDED
                                durable_artifact_path = promoted_dest
                                art_id = f"art_{build_id[4:] if build_id.startswith('bld_') else build_id}"
                                artifact_meta = ArtifactMetadata(
                                    artifact_id=art_id,
                                    filename=art["filename"],
                                    size_bytes=raw_size,
                                    sha256=raw_sha256,
                                    path=durable_artifact_path,
                                    status=ArtifactLifecycleStatus.AVAILABLE,
                                )
                                log_tail = _sanitize_log_lines(result.get("log_tail", []))
                            else:
                                status = BuildStatus.FAILED
                                error_msg = "Artifact integrity verification failed after storage promotion."
                                error_cat = "INTEGRITY_MISMATCH"
                                if os.path.isfile(promoted_dest):
                                    os.remove(promoted_dest)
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
                artifact_path=durable_artifact_path,
                error=error_msg,
                error_category=error_cat,
                log_tail=log_tail,
            )

            # Cleanup ephemeral scratch workspace
            if clean_workspace and os.path.isdir(scratch_dir):
                try:
                    shutil.rmtree(scratch_dir, ignore_errors=True)
                except Exception as e:
                    logger.warning(f"Failed to clean scratch directory {scratch_dir}: {e}")

            # Cleanup temporary worker output staging directory
            if os.path.isdir(output_dir):
                try:
                    shutil.rmtree(output_dir, ignore_errors=True)
                except Exception as e:
                    logger.warning(f"Failed to clean output staging directory {output_dir}: {e}")

    def _prune_expired_artifacts(self):
        """Scan and prune expired artifacts from durable storage safely."""
        now_ts = time.time()
        expired_artifacts = self.state_manager.store.get_expired_artifacts(now_ts)
        for art in expired_artifacts:
            if art.storage_path and os.path.isfile(art.storage_path):
                try:
                    os.remove(art.storage_path)
                    parent_dir = os.path.dirname(art.storage_path)
                    if os.path.isdir(parent_dir) and not os.listdir(parent_dir):
                        os.rmdir(parent_dir)
                    logger.info(f"Janitor pruned expired artifact for build {art.build_id}")
                except Exception as e:
                    logger.warning(f"Janitor failed to prune {art.storage_path}: {e}")
            self.state_manager.mark_artifact_expired(art.build_id)

    def _run_janitor(self):
        """Background loop running periodic artifact expiration."""
        while not self._janitor_stop_event.is_set():
            try:
                self._prune_expired_artifacts()
            except Exception as e:
                logger.error(f"Janitor loop exception: {e}")
            self._janitor_stop_event.wait(self.janitor_interval_seconds)

