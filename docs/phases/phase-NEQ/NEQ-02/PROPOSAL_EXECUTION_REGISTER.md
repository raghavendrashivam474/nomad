# NEQ-02 — Proposal Execution Register

| Proposal | Title | Finding(s) | Approval | Branch / PR | Status | Tests | Result | Remaining Risks |
|---|---|---|---|---|---|---|---|---|
| CP-003 | Centralize File Extension and MIME-Type Resolution in nomad_core | RD-002 | APPROVED 2026-12-30 | feature/NEQ-02-CP-003 (code commit a45a591, fix commit 8169b16) | Verified — pending owner review | Core 31/31; full mobile 456/456; focused server 37/37, terminal 57/57; analyzers clean | Duplicate resolver + helper removed; 3 commits (code, fix, docs); net -112 lines production, +1 canonical utility | None known. Cosmetic: BOM dropped on one rewritten file. Audit's editor-badge reference excluded (different concern) |
| CP-004 | Consolidate UI Theme Constants to Authoritative NomadBrand Tokens | RD-003, CQ-003, AF-002 | Pending | - | Not Started | - | - | Verify hex equivalence before approval |
| CP-007 | Strongly Typed Live Diagnostic Codec | (extract full entry) | Pending | - | Not Started | - | - | Extract authoritative scope before approval |
| CP-002 | Typed Exceptions & Tracing in Providers | (extract) | Pending | - | Not Started | - | - | Sprint 2 |
| CP-005 | Bounded Backoff Polling in Build Providers | (extract) | Pending | - | Not Started | - | - | Sprint 2; mock latency tests |
| CP-006 | Code Editor Debounce & Flush Tuning | (extract) | Pending | - | Not Started | - | - | Sprint 2; persistence tests |
| CP-001 | (extract authoritative entry) | (extract) | Pending | - | Not Started | - | - | Sequence per handover dependency analysis |
| CP-008 | Domain Model Unification | (see audit) | **EXCLUDED** | - | Deferred | - | - | ADR-004 gate |
| CP-009 | Deferred maintenance | DC-001, DC-002, DP-001 | **EXCLUDED** | - | Deferred | - | - | Unless separately authorized |
| CP-010 | Preservation of documented design decisions | Multiple | **INVARIANT** | - | Continuous | 476->487 baseline green | - | Consult PRESERVED_DESIGN_DECISIONS.md |