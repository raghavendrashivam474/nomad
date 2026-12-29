# Handover to NEQ-02: Implementation Roadmap & Execution Gates

**Milestone Transition:** NEQ-01 (Audit & Proposals) ➔ NEQ-02 (Authorized Improvements)  
**Baseline Anchor:** v-AL-14.1 (Commit: `0158e67`)  
**Date Created:** 2026-12-29 22:41:05 UTC  

---

## 1. Review & Authorization Gate (Section 11)
**CRITICAL:** No implementation work may commence in NEQ-02 until the engineering lead explicitly reviews and approves the change proposals. Approval of one proposal does not authorize another.

### Recommended Proposal Priority Matrix

| Phase | Proposal ID | Scope / Focus | Estimated Risk | Prerequisite |
|---|---|---|---|---|
| **Sprint 1 (Immediate)** | `CP-003` | Centralize MIME-types in nomad_core | Very Low | None |
| **Sprint 1 (Immediate)** | `CP-004` | Consolidate UI Theme Tokens to NomadBrand | Low | None |
| **Sprint 1 (Immediate)** | `CP-007` | Strongly Typed Live Diagnostic Codec | Low | None |
| **Sprint 2 (Refinement)**| `CP-002` | Typed Exceptions & Tracing in Providers | Low | None |
| **Sprint 2 (Refinement)**| `CP-005` | Bounded Backoff Polling in Build Providers | Low-Med | Mock latency tests |
| **Sprint 2 (Refinement)**| `CP-006` | Code Editor Debounce & Flush Tuning | Low | Persistence tests |
| **Sprint 3 (Structural)**| `CP-001` | Decompose WorkspaceView Sub-Panels | Medium | Split-pane tests |
| **Deferred / Special**  | `CP-008` | nomad_core Domain Unification | High | **Requires formal ADR-004** |
| **Deferred / Cleanup**  | `CP-009` | Experimental & Script Directory Cleanup | Very Low | Maintenance pass |
| **PROTECTED / LOCKED**  | `CP-010` | Strict Provider Isolation & Offline Starters | Zero Changes | **PROHIBITED TO REFAC** |

---

## 2. Hard Protected Boundaries for NEQ-02
Under no circumstances may the NEQ-02 developer modify the following mechanisms:
1. **Zero Silent Fallback:** If a selected build target fails or is unreachable, the orchestrator MUST fail with full transparency.
2. **In-Flight Build Snapshots:** In-flight builds must remain immutable against runtime setting changes.
3. **Codespaces / Local Server Isolation:** Keep configuration and client transports isolated.
4. **Binary-Safe Archive Engine:** Preserve all byte-exact packing and collision detection rules.

---

## 3. Verification Commands for NEQ-02 Execution
Before marking any proposal complete in NEQ-02, the developer must verify that the 476-test suite remains completely green:
```powershell
# Mobile App Suite (Must show 456 passed)
cd apps/nomad_mobile
flutter test --no-pub

# Core Package Suite (Must show 20 passed)
cd ../../packages/nomad_core
flutter test --no-pub
NEQ-01 Audit Phase formally closed. Ready for Lead Approval.
```