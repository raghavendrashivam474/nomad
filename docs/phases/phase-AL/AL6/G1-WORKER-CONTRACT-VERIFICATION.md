# AL-6 Gate G1 - Worker Contract Verification (Execution Evidence)

Date: 2026-12-19
Gate: G1 - verify actual AL-5 CLI arguments, JSON output, exit codes, cleanup behavior
Environment: Windows host, Python 3.13.14, baseline 3235b01 plus AL-6 branch commits
Method: direct execution of the real worker CLI. No mocks, no assumptions.

## Run 1 - Materialization failure (deliberate path-traversal input)

Input files contained a path traversal entry that the worker must reject itself.
Exit code: 1 (expected 1)

Worker result JSON (stdout):

    {
  "build_id": "g1-verify-matfail-001",
  "status": "FAILED",
  "duration_seconds": 0.05,
  "artifact": null,
  "error": "Materialization error: Unsafe file path rejected (path traversal): ../evil.txt",
  "error_category": "INVALID_INPUT",
  "log_tail": ""
}

Stderr: (empty)

## Run 2 - Template default project (empty files map), local Gradle failure

Exit code: skipped

Worker result JSON (stdout):

    (run skipped - Java present on host; success path deferred to Docker e2e, Gate G6)

Stderr: (skipped)

## Scratch and output state after runs (cleanup evidence)

  outputs\g1-verify-matfail-001  (1 bytes)

## Early G7 checkpoint

git diff 3235b01 HEAD over cloud-build-worker/, apps/, experiments/, packages/ is empty.
Protected paths are untouched.

## Notes

A console paste fault interrupted the first attempt at this block; this document
was regenerated from a fresh, idempotent re-execution of the same evidence runs.
