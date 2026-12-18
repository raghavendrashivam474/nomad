# ADR-003 — Cloud Build Worker Implementation Language

> **Date:** 2026-12-19 | **Status:** Accepted | **Scope:** AL-5

## Context

The cloud build worker must execute independently in a Linux container environment, materializing Android projects, invoking Gradle with bounded timeouts, discovering artifacts, calculating SHA-256 checksums, and reporting structured JSON results.

## Decision

Implement the standalone worker using **Python 3** (standard library only, zero external packages).

## Rationale

1. **Zero External Runtime Dependencies**: Standard library modules (`subprocess`, `hashlib`, `json`, `os`, `shutil`, `unittest`, `argparse`) cover 100% of worker responsibilities without `pip install` overhead.
2. **Reliable Subprocess & Timeout Control**: Python `subprocess.run(..., timeout=...)` provides robust OS-level process management, output capture, and clean termination.
3. **Decoupled Lifecycle**: The worker remains completely independent from the Dart Shelf server, satisfying the isolation requirement of AL-5.

## Consequences

- No dependency on Dart SDK inside the worker execution environment.
- Minimal container image layer additions.