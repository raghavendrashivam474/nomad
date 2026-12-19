"""
Nomad Cloud Build API — Build Executor (AL-6)
Runs the AL-5 worker's execute_build() in background threads.

Integration boundary: imports execute_build() directly from the
AL-5 worker module.  No subprocess, no file-based IPC.
"""
import os
import sys
import tempfile
import logging
from concurrent.futures import ThreadPoolExecutor, Future
from typing import Dict
from datetime import datetime, timezone

from models import BuildStatus
from state import BuildStateManager

logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Resolve the AL-5 worker source directory.
# Layout assumption (local dev):
#   <repo>/cloud-build-api/src/executor.py
#   <repo>/cloud-build-worker/src/worker.py
# In Docker the paths are overridden via environment variables.
# ---------------------------------------------------------------------------
_REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
_WORKER_SRC = os.path.join(_REPO_ROOT, "cloud-build-worker", "src")

if _WORKER_SRC not in sys.path:
    sys.path.insert(0, _WORKER_SRC)

from worker import execute_build  # noqa: E402  (AL-5 worker, unchanged)


class BuildExecutor:
    """Submits builds to a thread pool and updates state on completion."""

    def __init__(self, state_manager: BuildStateManager, max_workers: int = 2):
        self._pool = ThreadPoolExecutor(max_workers=max_workers)
        self._state = state_manager

        self._template_dir = os.environ.get(
            "NOMAD_WORKER_TEMPLATE_DIR",
            os.path.join(_REPO_ROOT, "cloud-build-worker", "templates", "android"),
        )
        self._wrapper_dir = os.environ.get(
            "NOMAD_WORKER_WRAPPER_DIR",
            os.path.join(_REPO_ROOT, "cloud-build-worker", "templates", "gradle_wrapper"),
        )
        self._scratch_root = os.environ.get(
            "NOMAD_SCRATCH_ROOT",
            os.path.join(tempfile.gettempdir(), "nomad-builds"),
        )
        self._output_root = os.environ.get(
            "NOMAD_OUTPUT_ROOT",
            os.path.join(tempfile.gettempdir(), "nomad-outputs"),
        )

    def submit_build(self, build_id: str, input_data: Dict) -> Future:
        """Queue a build and return the Future (caller can ignore it)."""
        return self._pool.submit(self._run_build, build_id, input_data)

    # ------------------------------------------------------------------
    def _run_build(self, build_id: str, input_data: Dict) -> None:
        """Execute the AL-5 worker and update state with the result."""
        self._state.update_status(
            build_id,
            BuildStatus.PREPARING,
            started_at=datetime.now(timezone.utc).isoformat(),
        )

        try:
            result = execute_build(
                input_data=input_data,
                template_dir=self._template_dir,
                wrapper_dir=self._wrapper_dir,
                scratch_root=self._scratch_root,
                output_root=self._output_root,
            )

            status = (
                BuildStatus.SUCCEEDED
                if result.get("status") == "SUCCEEDED"
                else BuildStatus.FAILED
            )

            artifact_path = None
            if result.get("artifact") and result["artifact"].get("path"):
                artifact_path = result["artifact"]["path"]

            self._state.update_status(
                build_id,
                status,
                completed_at=datetime.now(timezone.utc).isoformat(),
                duration_seconds=result.get("duration_seconds"),
                result=result,
                error=result.get("error"),
                error_category=result.get("error_category"),
                log_tail=result.get("log_tail"),
                artifact_path=artifact_path,
            )
            logger.info("Build %s finished: %s", build_id, status.value)

        except Exception as exc:
            logger.exception("Build %s crashed", build_id)
            self._state.update_status(
                build_id,
                BuildStatus.FAILED,
                completed_at=datetime.now(timezone.utc).isoformat(),
                error=f"Executor error: {exc}",
                error_category="UNKNOWN",
            )
