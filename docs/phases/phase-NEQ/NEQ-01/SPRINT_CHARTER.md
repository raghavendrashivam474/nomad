# NEQ-01 Sprint Charter — Codebase Audit & Change Proposals

**Project:** Nomad  
**Engineering Initiative:** Nomad Engineering Quality (NEQ)  
**Milestone:** NEQ-01  
**Baseline:** v-AL-14.1 (Commit: `0158e67`)  
**Documentation Root:** `docs/phases/phase-NEQ/NEQ-01/`  
**Execution Mode:** Read-only audit, evidence collection, documentation, and change proposals  
**Implementation Authorization:** Strictly NOT granted under NEQ-01  
**Date Created:** 2026-12-29 22:23:22 UTC  

---

## 1. Mission
Nomad has reached a concrete, functioning product stage with established capabilities across mobile, core architecture, local build server, and cloud build worker integrations. The engineering priority under NEQ-01 is to establish a rigorous, evidence-based understanding of codebase quality, efficiency, dead code, redundancy, and architectural clarity without compromising existing product capabilities.

The objective is to establish an audit package that identifies improvements to make Nomad:
1. Easier to maintain.
2. More efficient at runtime.
3. Lighter in packaging and memory footprint.
4. Understandable to future engineers.
5. Free of unnecessary complexity without sacrificing functionality.

---

## 2. Critical Execution Boundary
NEQ-01 is **strictly non-destructive**.

### Authorized Activities
- Inspect source code, manifests, and lockfiles.
- Run static analysis and automated test suites.
- Inspect build configurations and application packaging.
- Run diagnostic, measurement, and profiling commands.
- Record findings with exact locations and evidence.
- Create audit documentation and proposed changes in `docs/phases/phase-NEQ/NEQ-01/`.

### Explicitly Prohibited Activities
- Deleting existing source files or assets.
- Refactoring, consolidating, or cleaning up code.
- Removing or updating dependencies.
- Renaming or reorganizing directories.
- Altering database schemas or migrations.
- Modifying provider selection, build contracts, or routing.
- Changing application UI or workflows.
- Silently patching issues.

---

## 3. Protected Architectural Capabilities
The following areas are explicitly protected product capabilities and must not be altered:
- Strict build provider selection with **no silent fallback**.
- In-flight build provider snapshotting.
- GitHub Codespaces OAuth and container orchestration.
- Local build server discovery and pairing.
- Secure artifact validation, signature check, and delivery.
- Project archive integrity and non-destructive import.
- Android starter project generation.
- Adaptive workspace shell and editor state preservation.

---

## 4. Deliverables Index
- [x] `SPRINT_CHARTER.md` — Mission, boundaries, scope, exit criteria.
- [x] `BASELINE_SNAPSHOT.md` — Repository identity, baseline checks, component inventory.
- [x] `AUDIT_METHODOLOGY.md` — Inspection rules, toolchain, finding classification taxonomy.
- [ ] `CODE_QUALITY_AUDIT.md` — Workstream A findings.
- [ ] `REDUNDANCY_REGISTER.md` — Workstream B findings.
- [ ] `DEAD_CODE_AND_FILE_AUDIT.md` — Workstream C findings.
- [ ] `DEPENDENCY_AUDIT.md` — Workstream D findings.
- [ ] `RUNTIME_EFFICIENCY_AUDIT.md` — Workstream E findings.
- [ ] `APPLICATION_FOOTPRINT_AUDIT.md` — Workstream F findings.
- [ ] `ARCHITECTURE_AUDIT.md` — Workstream G findings.
- [ ] `FINDINGS_REGISTER.md` — Central index of all unique findings.
- [ ] `CHANGE_PROPOSALS.md` — Detailed, review-ready change proposals.
- [ ] `AUDIT_COMPLETION_REPORT.md` — Summary report and milestone closure.
- [ ] `HANDOVER_TO_NEQ-02.md` — Approved proposal sequencing for NEQ-02.

---

## 5. Exit Criteria Gate
NEQ-01 is complete only when all seven workstreams have been investigated, every finding has verified evidence and exact locations, all change proposals follow the `Evidence → Reason → Expected Benefit → Risk → Verification → Approval` standard, and zero product code has been modified.
