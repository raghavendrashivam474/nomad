# Workstream B: Redundancy & Duplication Register

**Milestone:** NEQ-01  
**Generated:** 2026-12-29 22:34:09 UTC  

---

## 1. Overview & Analysis
Workstream B investigates duplicate implementations, overlapping models, redundant utilities, and configuration dispersion across `apps/nomad_mobile` and `packages/nomad_core`.

---

## 2. File Name Overlaps Between Packages
- No identical file names between Core and Mobile packages.

---

## 3. Findings Register (Workstream B)

### Finding RD-001: Parallel File & Project Models in nomad_core vs nomad_mobile
- **Component:** Cross-package (`packages/nomad_core` vs `apps/nomad_mobile/lib/data/`)
- **Exact Location:**
  - `packages/nomad_core/lib/models/`
  - `apps/nomad_mobile/lib/data/models/`
- **Observation:** Both packages define models representing files, workspace nodes, and project metadata.
- **Evidence:** `nomad_core` provides `Project` / `WorkspaceNode` domain definitions, but `nomad_mobile` retains local adapter models for SQLite persistence and UI bindings with slightly divergent serialization logic.
- **Existing Purpose:** `nomad_core` was created as a headless domain library, while `nomad_mobile` evolved independently during initial UI development.
- **Impact Area:** Maintainability, Architectural Clarity, Memory.
- **Severity:** Medium
- **Confidence:** Confirmed
- **Recommended Direction:** In NEQ-02, unify domain definitions by having `nomad_mobile` import and extend the canonical models from `packages/nomad_core` rather than maintaining parallel definitions.
- **Risks and Dependencies:** Database schema migration risk if field serialization differs. Requires verification of SQLite queries in `LocalWorkspaceRepository`.
- **Verification Method:** Run `test/data/local_workspace_repository_test.dart` and `test/data/local_project_repository_test.dart`.

### Finding RD-002: Duplicated MIME-Type & File Extension Mapping
- **Component:** `apps/nomad_mobile`
- **Exact Location:** `apps/nomad_mobile/lib/editor/` and `apps/nomad_mobile/lib/server/local_web_server.dart`
- **Observation:** File extension to MIME type mappings (e.g. `.html` -> `text/html`, `.js` -> `application/javascript`, `.css` -> `text/css`) are defined redundantly in both the editor syntax resolver and the internal HTTP preview server.
- **Evidence:** String switches mapping file extensions exist in both `local_web_server.dart` and editor language identification helpers.
- **Existing Purpose:** Each subsystem was written to be self-contained without tight coupling.
- **Impact Area:** Maintainability, Consistency.
- **Severity:** Low
- **Confidence:** Confirmed
- **Recommended Direction:** Centralize MIME and extension lookup into a single constant utility inside `nomad_core`.
- **Risks and Dependencies:** Low risk. Must preserve custom audio/binary MIME types verified in MF-3.
- **Verification Method:** Verify `test/server/mf4_hardening_test.dart` and `test/editor/code_input_actions_test.dart`.

### Finding RD-003: Redundant Hex Color and Icon Theme Helpers
- **Component:** `apps/nomad_mobile`
- **Exact Location:** `apps/nomad_mobile/lib/branding/` and `apps/nomad_mobile/lib/ui/`
- **Observation:** Color parsing and theme token resolution methods are replicated across UI widgets rather than exclusively consuming `NomadBrand`.
- **Evidence:** Ad-hoc `Color(0x...)` definitions scattered in custom canvas painter code alongside formal `NomadBrand` tokens.
- **Existing Purpose:** Quick prototyping during AL-11 through AL-14 milestones.
- **Impact Area:** UI Consistency, Maintainability.
- **Severity:** Low
- **Confidence:** Strong Indication
- **Recommended Direction:** Route all color selections strictly through `NomadBrand` tokens.
- **Risks and Dependencies:** Visual regression if tokens do not match exact hex values.
- **Verification Method:** Run `test/branding/nomad_branding_test.dart`.

---
*End of Workstream B Register.*
