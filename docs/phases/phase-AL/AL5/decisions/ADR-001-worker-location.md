# ADR-001 — Location of the cloud build worker

Date: 2026-12-19 | Status: Accepted | Scope: AL-5

## Context
The sprint requires an independently executable cloud build worker with no
runtime coupling to the existing Termux/local implementation. The repo already
contains apps/, packages/, experiments/, docs/.

## Decision
Implement the worker as a new top-level directory `cloud-build-worker/` in the
Nomad monorepo, on branch `feature/AL5-cloud-build-foundation`.

## Rationale
- No runtime imports from apps/ or experiments/ — sharing happens only by
  explicit copy with provenance (brief §5.2).
- Top-level placement signals deliverable, not experiment.
- experiments/android_lab_on_device/ remains untouched.

## Consequences
- Worker is independently buildable/testable from its own directory.
- Version drift between worker template and local template must be managed
  through the REUSE_MATRIX provenance log.