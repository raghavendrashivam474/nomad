# NEQ-02 — Proposal Approval Record

This document records formal proposal-level implementation approvals and rejections by the Engineering Owner.
**Rule:** No production code is modified without an explicit `Approved` entry in this record.
**Authority:** `../NEQ-01/CHANGE_PROPOSALS.md` — scope below is transcribed from the authoritative proposal entries, never inferred.

## Record Corrections

- 2026-12-30: Initial scaffold of this record used placeholder scope inferred from proposal numbering, which conflicted with the authoritative `CHANGE_PROPOSALS.md` entries. All entries were rewritten against the authoritative text before any production change. No production source files had been modified at correction time.

---

## Sprint 1 — Initial Batch (Handover: Immediate)

### CP-003: Centralize File Extension and MIME-Type Resolution in nomad_core
- **Finding ID:** RD-002 (Duplicated MIME-Type & File Extension Mapping — Low / Confirmed)
- **Decision:** APPROVED
- **Approver:** Engineering Owner
- **Date:** 2026-12-30
- **Authorized Scope:** Create `NomadMimeTypes` utility in `packages/nomad_core` with canonical extension-to-MIME resolution; export it to the mobile app; refactor `apps/nomad_mobile/lib/server/local_web_server.dart` to consume it.
- **Conditions/Restrictions:** Default fallback MUST remain `application/octet-stream`. Zero behavioral change to served content types.
- **Required Verification:** `flutter test test/server/mf4_hardening_test.dart` + full 476-test suite + analyzer.
- **Rollback:** Revert import and restore switch statements.

### CP-004: Consolidate UI Theme Constants to Authoritative NomadBrand Tokens
- **Finding IDs:** RD-003, CQ-003, AF-002
- **Decision:** PENDING_OWNER_DECISION (to be requested after CP-003 verification)
- **Authorized Scope (from proposal):** Replace raw hex literals in `apps/nomad_mobile/lib/ui/` with `NomadBrand` semantic tokens.
- **Conditions/Restrictions:** Tokens must match exact intended hex codes.

### CP-007: Strongly Typed Live Diagnostic Codec
- **Decision:** PENDING_OWNER_DECISION
- **Authorized Scope:** Extract full entry from CHANGE_PROPOSALS.md before approval. Scope must not be inferred.

---

## Sprint 2 — Refinement Batch (Handover)

| Proposal | Title (from handover) | Decision |
|---|---|---|
| CP-002 | Typed Exceptions & Tracing in Providers | Pending (post Sprint 1) |
| CP-005 | Bounded Backoff Polling in Build Providers | Pending (post Sprint 1) |
| CP-006 | Code Editor Debounce & Flush Tuning | Pending (post Sprint 1) |
| CP-001 | (extract authoritative entry before approval) | Pending |

## Excluded / Preserved

| Proposal | Gate | Decision |
|---|---|---|
| CP-008 | ADR-004 | DEFERRED — excluded from routine NEQ-02 |
| CP-009 | Maintenance gate | DEFERRED — excluded unless separately authorized |
| CP-010 | Continuous | PRESERVED INVARIANTS — mandatory across all PRs |
