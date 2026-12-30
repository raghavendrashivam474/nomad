# NEQ-02 — Implementation Plan

- **Authoritative Baseline:** v-NEQ-01 (853566f) — 476/476 tests, 0 analyzer issues (verified)
- **Strategy:** One approved proposal per isolated branch, one reviewable PR, one verification record.
- **Scope Authority:** NEQ-01 CHANGE_PROPOSALS.md. Titles below are transcribed, never inferred.

## Execution Sequence (per HANDOVER_TO_NEQ-02.md)

### Sprint 1 — Immediate (low-risk pipeline validation)
1. **CP-003** Centralize MIME-type resolution in nomad_core — IN PROGRESS (branch `feature/NEQ-02-CP-003`)
2. **CP-004** Consolidate UI Theme Constants to NomadBrand tokens — pending CP-003 verification + approval
3. **CP-007** Strongly Typed Live Diagnostic Codec — pending; extract full proposal entry first

### Sprint 2 — Refinement
4. **CP-002** Typed Exceptions & Tracing in Providers
5. **CP-005** Bounded Backoff Polling in Build Providers
6. **CP-006** Code Editor Debounce & Flush Tuning
7. **CP-001** (extract authoritative entry; sequence per dependency analysis)

### Excluded / Preserved
- **CP-008** Domain Model Unification — DEFERRED to ADR-004
- **CP-009** Dependency & Lockfile Maintenance — DEFERRED
- **CP-010** Architectural Invariants — ACTIVE, consult PRESERVED_DESIGN_DECISIONS.md
