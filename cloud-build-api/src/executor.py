"""
Nomad Cloud Build API - Build Execution Adapter (AL-6, post-review revision)

Responsibilities:
- Bounded admission control (explicit, not delegated to ThreadPoolExecutor)
- Scheduling the AL-5 worker through its documented CLI interface
- Translating worker JSON results into build records

Integration boundary (ADR-005):
The AL-5 worker lives in cloud-build-worker/ (hyphenated path, flat imports)
and is NOT imported as a Python package. The adapter invokes:

    <python> worker.py --input <json> --template-dir ... --wrapper-dir ...
        --scratch-root ... --output-root ...

and parses the result JSON from stdout, cross-checked against the exit code.
This avoids sys.path manipulation and any modification of established AL-5
code, and provides process isolation between the API and the build engine.

Cleanup semantics (review point F):
clean_workspace removes only the worker's scratch source workspace.
Verified artifacts under output_root/<build_id>/ are owned by this layer and
removed only by the retention policy (TTL janitor / record eviction /
startup sweep). The worker never deletes artifacts.

Cancellation: not offered in AL-6. Future.cancel() cannot terminate a running
Gradle process, so the API does not advertise cancellation it cannot honor.
"""
import json
import logging
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from typing import Dict, Optional

from models import BuildStatus, MAX_LOG_TAIL_CHARS
from state import BuildStateManager, utcnow_iso

logger = logging.getLogger(__name__)

_REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
_DEFAULT_WORKER_PY = os.path.join(_REPO_ROOT, "cloud-build-worker", "src", "worker.py")
_DEFAULT_TEMPLATE_DIR = os.path.join(_REPO_ROOT, "cloud-build-worker", "templates", "android")
_DEFAULT_WRAPPER_DIR = os.path.join(_REPO_ROOT, "cloud-build-worker", "templates", "gradle_wrapper")


class BuildAdmissionError(RuntimeError):
    """Submission exceeded bounded capacity. Maps to HTTP 503."""


class AdmissionControl:
    """Explicit bounded admission (review point C).

    in_flight counts accepted-but-not-terminal builds (queued + running).
    active counts builds currently executing. Excess submissions raise
    BuildAdmissionError; capacity is released on every terminal outcome.
    """

    def __init__(self, max_active: int, max_in_flight: int):
        self._lock = threading.Lock()
        self.max_active = max_active
        self.max_in_flight = max_in_flight
        self.active = 0
        self.in_flight = 0

    def acquire(self) -> None:
        with self._lock:
            if self.in_flight >= self.max_in_flight:
                raise BuildAdmissionError(
                    f"in-flight builds {self.in_flight} reached limit {self.max_in_flight}"
                )
            self.in_flight += 1

    def begin_running(self) -> None:
        with self._lock:
            self.active += 1

    def finish(self) -> None:
        with self._lock:
            self.active = max(0, self.active - 1)
            self.in_flight = max(0, self.in_flight - 1)

    def snapshot(self) -> Dict[str, int]:
        with self._lock:
            return {
                "active": self.active,
                "in_flight": self.in_flight,
                "max_active": self.max_active,
                "max_in_flight": self.max_in_flight,
            }


class BuildExecutor:
    def __init__(
        self,
        state_manager: BuildStateManager,
        max_active: int = 1,
        max_in_flight: int = 4,
        artifact_ttl_seconds: int = 3600,
        record_ttl_seconds: int = 86400,
        janitor_interval_seconds: int = 60,
    ):
        self._state = state_manager
        self._pool = ThreadPoolExecutor(
            max_workers=max_active, thread_name_prefix="nomad-build"
        )
        self.admission = AdmissionControl(max_active, max_in_flight)

        env = os.environ
        self._worker_py = env.get("NOMAD_WORKER_PY", _DEFAULT_WORKER_PY)
        self._python_exe = env.get("NOMAD_WORKER_PYTHON", sys.executable)
        self._template_dir = env.get("NOMAD_WORKER_TEMPLATE_DIR", _DEFAULT_TEMPLATE_DIR)
        self._wrapper_dir = env.get("NOMAD_WORKER_WRAPPER_DIR", _DEFAULT_WRAPPER_DIR)
        self._scratch_root = env.get(
            "NOMAD_SCRATCH_ROOT", os.path.join(tempfile.gettempdir(), "nomad-builds")
        )
        self._output_root = env.get(
            "NOMAD_OUTPUT_ROOT", os.path.join(tempfile.gettempdir(), "nomad-outputs")
        )
        self._outer_margin = int(env.get("NOMAD_OUTER_TIMEOUT_MARGIN", "60"))
        self._artifact_ttl = artifact_ttl_seconds
        self._record_ttl = record_ttl_seconds
        self._janitor_interval = janitor_interval_seconds

        # Fail fast on a broken worker boundary (ADR-005).
        if not os.path.isfile(self._worker_py):
            raise RuntimeError(
                f"AL-5 worker CLI not found at {self._worker_py} "
                "(set NOMAD_WORKER_PY to override)"
            )
        if not os.path.isdir(self._template_dir):
            raise RuntimeError(f"Worker template dir not found: {self._template_dir}")
        if not os.path.isdir(self._wrapper_dir):
            raise RuntimeError(f"Gradle wrapper dir not found: {self._wrapper_dir}")

        os.makedirs(self._scratch_root, exist_ok=True)
        os.makedirs(self._output_root, exist_ok=True)
        self._startup_sweep()

        self._janitor_stop = threading.Event()
        self._janitor = threading.Thread(
            target=self._janitor_loop, daemon=True, name="nomad-janitor"
        )
        self._janitor.start()

    # ------------------------------------------------------------------
    # Public API
    # ------------------------------------------------------------------
    def submit_build(self, build_id: str, input_data: Dict) -> None:
        """Admit and schedule a build. Raises BuildAdmissionError on capacity."""
        self.admission.acquire()
        try:
            self._pool.submit(self._run_build, build_id, input_data)
        except Exception:
            self.admission.finish()
            raise

    def shutdown(self) -> None:
        self._janitor_stop.set()
        self._pool.shutdown(wait=False)

    # ------------------------------------------------------------------
    # Build execution
    # ------------------------------------------------------------------
    def _run_build(self, build_id: str, input_data: Dict) -> None:
        self.admission.begin_running()
        started = time.time()
        input_path = os.path.join(self._scratch_root, f"{build_id}.input.json")
        try:
            self._state.update(
                build_id, status=BuildStatus.RUNNING, started_at=utcnow_iso()
            )
            with open(input_path, "w", encoding="utf-8") as f:
                json.dump(input_data, f)

            cmd = [
                self._python_exe,
                self._worker_py,
                "--input", input_path,
                "--template-dir", self._template_dir,
                "--wrapper-dir", self._wrapper_dir,
                "--scratch-root", self._scratch_root,
                "--output-root", self._output_root,
            ]
            # Outer timeout is a safety net; the worker's internal Gradle
            # timeout remains the primary control (AL-5 behavior preserved).
            outer_timeout = (
                int(input_data.get("timeout_seconds", 300)) + self._outer_margin
            )
            try:
                proc = subprocess.run(
                    cmd, capture_output=True, text=True, timeout=outer_timeout
                )
            except subprocess.TimeoutExpired:
                self._finish_failed(
                    build_id, started,
                    error=f"build exceeded outer timeout of {outer_timeout}s",
                    category="TIMEOUT",
                )
                return

            result = self._parse_worker_output(proc)
            if result is None:
                logger.error(
                    "Worker for %s produced invalid output (exit=%s) stderr tail: %s",
                    build_id, proc.returncode, (proc.stderr or "")[-2000:],
                )
                self._finish_failed(
                    build_id, started,
                    error="worker did not return a valid result document",
                    category="UNKNOWN",
                )
                return

            worker_status = result.get("status")
            if worker_status == "SUCCEEDED" and proc.returncode != 0:
                # Never report success on conflicting signals.
                self._finish_failed(
                    build_id, started,
                    error="worker reported SUCCEEDED but exited nonzero",
                    category="UNKNOWN",
                )
                return

            if worker_status == "SUCCEEDED":
                self._finish_succeeded(build_id, started, result)
            else:
                self._finish_failed(
                    build_id, started,
                    error=result.get("error") or "build failed",
                    category=result.get("error_category") or "UNKNOWN",
                    log_tail=result.get("log_tail"),
                )
        except Exception as exc:
            logger.exception("Build %s crashed in adapter", build_id)
            self._finish_failed(
                build_id, started,
                error=f"adapter error: {exc}", category="UNKNOWN",
            )
        finally:
            try:
                if os.path.exists(input_path):
                    os.remove(input_path)
            except OSError:
                pass
            self.admission.finish()

    def _finish_succeeded(self, build_id, started, result):
        artifact = result.get("artifact") or {}
        artifact_path = artifact.get("path")
        if artifact_path and not os.path.isfile(artifact_path):
            logger.error(
                "Build %s SUCCEEDED but artifact missing at %s",
                build_id, artifact_path,
            )
        self._state.update(
            build_id,
            status=BuildStatus.SUCCEEDED,
            completed_at=utcnow_iso(),
            completed_epoch=time.time(),
            duration_seconds=result.get("duration_seconds"),
            artifact_path=artifact_path,
            artifact_filename=artifact.get("filename"),
            artifact_size_bytes=artifact.get("size_bytes"),
            artifact_sha256=artifact.get("sha256"),
            log_tail=self._sanitize_log(result.get("log_tail")),
        )
        logger.info("Build %s SUCCEEDED (%.1fs)", build_id, time.time() - started)

    def _finish_failed(self, build_id, started, error, category, log_tail=None):
        self._state.update(
            build_id,
            status=BuildStatus.FAILED,
            completed_at=utcnow_iso(),
            completed_epoch=time.time(),
            duration_seconds=round(time.time() - started, 2),
            error=error,
            error_category=category,
            log_tail=self._sanitize_log(log_tail),
        )
        logger.info("Build %s FAILED [%s]: %s", build_id, category, error)

    def _parse_worker_output(self, proc) -> Optional[Dict]:
        try:
            parsed = json.loads(proc.stdout or "")
            return parsed if isinstance(parsed, dict) else None
        except (json.JSONDecodeError, TypeError):
            return None

    def _sanitize_log(self, text: Optional[str]) -> Optional[str]:
        if not text:
            return text
        t = text.replace(self._scratch_root, "<workspace>")
        t = t.replace(self._output_root, "<output>")
        if len(t) > MAX_LOG_TAIL_CHARS:
            t = t[:MAX_LOG_TAIL_CHARS] + "\n...[truncated]"
        return t

    # ------------------------------------------------------------------
    # Retention janitor & startup sweep
    # ------------------------------------------------------------------
    def _janitor_loop(self) -> None:
        while not self._janitor_stop.wait(self._janitor_interval):
            try:
                self._janitor_pass()
            except Exception:
                logger.exception("Janitor pass failed")

    def _janitor_pass(self) -> None:
        now = time.time()
        for build_id, completed_epoch, artifact_path in self._state.terminal_snapshot():
            if completed_epoch is None:
                continue
            age = now - completed_epoch
            if age > self._artifact_ttl and artifact_path and os.path.isfile(artifact_path):
                try:
                    os.remove(artifact_path)
                    self._state.mark_artifact_expired(build_id)
                    logger.info("Artifact for %s expired (age %ds)", build_id, int(age))
                except OSError:
                    logger.warning("Could not remove expired artifact for %s", build_id)
            if age > self._record_ttl:
                if artifact_path and os.path.isfile(artifact_path):
                    try:
                        os.remove(artifact_path)
                    except OSError:
                        pass
                self._state.evict(build_id)
                logger.info("Record %s evicted (age %ds)", build_id, int(age))

    def _startup_sweep(self) -> None:
        """Remove orphaned build directories from previous process runs.

        In-memory state is empty at startup, so prior build outputs are
        unreachable (their IDs are unknown to a restarted process). Sweeping
        prevents unbounded disk growth and makes restart behavior explicit
        instead of misleading. Single-instance assumption documented in
        API_ARCHITECTURE.md.
        """
        removed = 0
        for root in (self._scratch_root, self._output_root):
            if not os.path.isdir(root):
                continue
            for entry in os.listdir(root):
                path = os.path.join(root, entry)
                try:
                    if os.path.isdir(path):
                        shutil.rmtree(path, ignore_errors=True)
                    else:
                        os.remove(path)
                    removed += 1
                except OSError:
                    pass
        if removed:
            logger.info("Startup sweep removed %d orphaned entries", removed)
