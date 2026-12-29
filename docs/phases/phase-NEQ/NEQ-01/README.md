# NEQ-01 — Documentation Hub & Developer Navigation Guide

**Engineering Initiative:** Nomad Engineering Quality (NEQ)  
**Milestone:** NEQ-01 (Codebase Audit & Change Proposals)  
**Baseline Anchor:** `v-AL-14.1` (Commit: `0158e67`)  
**Functional Health:** 476 / 476 Tests Passing (100% Green)  
**Execution Boundary:** Read-Only Audit (Zero Production Code Modified)  
**Last Updated:** 2026-12-29 22:47:31 UTC  

---

## 🧭 Choose Your Reading Path

Don't read all 15 files in order unless you really want to. Pick the path matching your role or current goal:

```text
┌────────────────────────────────────────────────────────────────────────┐
│ WHERE DO YOU WANT TO GO?                                               │
├───────────────────────────┬────────────────────────────────────────────┤
│ I want to review/approve  │ 👉 Path 1: Reviewer Fast-Track (5 mins)    │
│ I am implementing NEQ-02  │ 👉 Path 2: Implementation Developer Track  │
│ I want to know why X is   │ 👉 Path 3: Architectural Decisions & Why   │
│ built the way it is       │ We Didn't Touch Certain Code               │
│ I want raw audit evidence │ 👉 Path 4: Deep Workstream Investigation   │
└───────────────────────────┴────────────────────────────────────────────┘
```

---

### 👉 Path 1: Reviewer Fast-Track (5 minutes)

If you are the Tech Lead or Reviewer deciding what gets approved for NEQ-02:

1. **[`AUDIT_COMPLETION_REPORT.md`](./AUDIT_COMPLETION_REPORT.md)** — Executive summary of scope, answers to the 5 core audit questions, and boundary compliance.
2. **[`CHANGE_PROPOSALS.md`](./CHANGE_PROPOSALS.md)** — The 10 review-ready proposals formatted as `Evidence → Reason → Benefit → Risk → Verification`.
3. **[`HANDOVER_TO_NEQ-02.md`](./HANDOVER_TO_NEQ-02.md)** — Proposed rollout sequencing (Sprint 1, 2, 3), prerequisites, and approval gate.

---

### 👉 Path 2: Implementation Developer (NEQ-02 Assigned Work)

If you are writing code in NEQ-02:

1. **[`HANDOVER_TO_NEQ-02.md`](./HANDOVER_TO_NEQ-02.md)** — Read your assigned sprint scope, prerequisites, and mandatory verification commands.
2. **[`CHANGE_PROPOSALS.md`](./CHANGE_PROPOSALS.md)** — Read the specific Proposal ID (`CP-001` through `CP-010`) you are assigned to implement. Check the **Testing Requirements** and **Rollback Strategy**.
3. **[`PRESERVED_DESIGN_DECISIONS.md`](./PRESERVED_DESIGN_DECISIONS.md)** — Read what you **MUST NOT** refactor (Protected Capabilities).
4. **[`BASELINE_SNAPSHOT.md`](./BASELINE_SNAPSHOT.md)** — Reference test commands and baseline outputs to ensure you maintain 100% test pass rates.

---

### 👉 Path 3: Architecture & Preserved Decisions

If you are wondering *"Why does Nomad do X this way?"* or *"Can we clean up this verbose code?"*:

1. **[`PRESERVED_DESIGN_DECISIONS.md`](./PRESERVED_DESIGN_DECISIONS.md)** — Dedicated register explaining why Starter String Literals, Build Provider Isolation, and the 200-Event Buffer are preserved, along with the exact triggers for when to revisit them in the future.
2. **[`ARCHITECTURE_AUDIT.md`](./ARCHITECTURE_AUDIT.md)** — Abstraction layers, contract boundaries, and protected capabilities.
3. **[`SPRINT_CHARTER.md`](./SPRINT_CHARTER.md)** — Section 3: Protected Architectural Capabilities inventory.

---

### 👉 Path 4: Deep Workstream Investigation

If you need raw data, AST scan results, line numbers, or specific code snippets:

1. **[`FINDINGS_REGISTER.md`](./FINDINGS_REGISTER.md)** — Central index of all 18 unique findings (`CQ-001` to `AR-003`).
2. **[`CODE_QUALITY_AUDIT.md`](./CODE_QUALITY_AUDIT.md)** — God files (>400 LOC), generic catch blocks, TODO markers.
3. **[`REDUNDANCY_REGISTER.md`](./REDUNDANCY_REGISTER.md)** — Parallel core/mobile models, MIME switches, theme constants.
4. **[`DEAD_CODE_AND_FILE_AUDIT.md`](./DEAD_CODE_AND_FILE_AUDIT.md)** — Unreferenced files, `experiments/` directory status, asset checks.
5. **[`DEPENDENCY_AUDIT.md`](./DEPENDENCY_AUDIT.md)** — Third-party package import audit, version pinning.
6. **[`RUNTIME_EFFICIENCY_AUDIT.md`](./RUNTIME_EFFICIENCY_AUDIT.md)** — Polling loops, timers, editor debouncing.
7. **[`APPLICATION_FOOTPRINT_AUDIT.md`](./APPLICATION_FOOTPRINT_AUDIT.md)** — Asset weights and template compilation metrics.

---

## 🗂️ Complete Deliverables Catalog (15 Files)

| File Name | Primary Purpose | Key Audience |
|---|---|---|
| **[`README.md`](./README.md)** | Directory navigation hub & reading paths (this file) | Everyone |
| **[`SPRINT_CHARTER.md`](./SPRINT_CHARTER.md)** | Mission, scope boundaries, protected areas, exit criteria | Tech Lead / Auditor |
| **[`BASELINE_SNAPSHOT.md`](./BASELINE_SNAPSHOT.md)** | Git commit, 476 passing test logs, component manifests | Developer / Auditor |
| **[`AUDIT_METHODOLOGY.md`](./AUDIT_METHODOLOGY.md)** | Finding schema (13 points), proposal schema, taxonomy | Auditor / QA |
| **[`CODE_QUALITY_AUDIT.md`](./CODE_QUALITY_AUDIT.md)** | Workstream A: Complexity, God widgets, error handling | Developer |
| **[`REDUNDANCY_REGISTER.md`](./REDUNDANCY_REGISTER.md)** | Workstream B: Duplicated logic, parallel domain models | Developer / Architect |
| **[`DEAD_CODE_AND_FILE_AUDIT.md`](./DEAD_CODE_AND_FILE_AUDIT.md)** | Workstream C: Unreferenced files, experiments directory | Developer |
| **[`DEPENDENCY_AUDIT.md`](./DEPENDENCY_AUDIT.md)** | Workstream D: Pubspec dependencies & import mapping | Developer / DevOps |
| **[`RUNTIME_EFFICIENCY_AUDIT.md`](./RUNTIME_EFFICIENCY_AUDIT.md)** | Workstream E: Timers, polling backoff, disk debouncing | Developer |
| **[`APPLICATION_FOOTPRINT_AUDIT.md`](./APPLICATION_FOOTPRINT_AUDIT.md)** | Workstream F: Asset sizes, starter template bytecode weights | Developer / Mobile Lead |
| **[`ARCHITECTURE_AUDIT.md`](./ARCHITECTURE_AUDIT.md)** | Workstream G: Structural complexity, layer separation | Architect / Lead |
| **[`FINDINGS_REGISTER.md`](./FINDINGS_REGISTER.md)** | Central index of all 18 unique findings (CQ, RD, DC, DP, RE, AF, AR) | Everyone |
| **[`CHANGE_PROPOSALS.md`](./CHANGE_PROPOSALS.md)** | 10 review-ready change proposals (CP-001 to CP-010) | Reviewer / Developer |
| **[`PRESERVED_DESIGN_DECISIONS.md`](./PRESERVED_DESIGN_DECISIONS.md)** | Intentionally preserved patterns + future reconsideration triggers | Architect / Developer |
| **[`AUDIT_COMPLETION_REPORT.md`](./AUDIT_COMPLETION_REPORT.md)** | Executive milestone summary & verification gate answers | Management / Lead |
| **[`HANDOVER_TO_NEQ-02.md`](./HANDOVER_TO_NEQ-02.md)** | Implementation phasing, prerequisites, and approval gate | NEQ-02 Developer |

---

## 🏷️ Finding ID Prefix Cheat-Sheet

Every finding across the audit uses this standardized prefix convention:

| Prefix | Domain | Focus Area |
|---|---|---|
| **`CQ`** | Code Quality | Readability, high LOC, silent catch blocks, maintainability |
| **`RD`** | Redundancy | Duplicate logic, overlapping models, repeated switches |
| **`DC`** | Dead Code & Files | Unused classes, orphaned assets, legacy scripts, spikes |
| **`DP`** | Dependencies | Package usage, loose version constraints, transitive weight |
| **`RE`** | Runtime Efficiency | Polling frequencies, memory buffers, I/O debouncing |
| **`AF`** | Application Footprint | Static asset weights, compiled string literal metrics |
| **`AR`** | Architecture | Provider contracts, layer cohesion, protected boundaries |

---

## 🔒 Protected Capabilities Summary (Do Not Refactor)

The following architectural mechanisms were verified as vital to Nomad's reliability and **must not be refactored or simplified in NEQ-02**:

1. **Strict Build Provider Selection:** Zero silent fallback. If a targeted provider is DOWN, it fails honestly.
2. **In-Flight Snapshot Immutability:** Changing settings does not redirect active in-flight builds.
3. **Provider Configuration Isolation:** Local Server settings never mutate Cloud static properties.
4. **Binary-Safe Archive Engine:** Raw bytes (0x00, non-UTF8) and collision checks strictly preserved.
5. **Offline Embedded Starter Generation:** Instant zero-network template generation.
6. **200-Event Ring Buffer:** Strictly bounded memory retention for live diagnostics.

*(See [`PRESERVED_DESIGN_DECISIONS.md`](./PRESERVED_DESIGN_DECISIONS.md) for full context and future reconsideration triggers).*

---

*Generated by NEQ-01 Documentation Workflow.*