# NEQ-01 Review-Ready Change Proposals

**Milestone:** NEQ-01 — Codebase Audit & Change Proposals  
**Generated:** 2026-12-29 22:41:05 UTC  
**Standard:** `Evidence → Reason → Expected Benefit → Risk → Verification → Approval`  

---

## Proposal CP-001: Decompose WorkspaceView Sub-Panels into Presentation Components
- **Proposal ID:** `CP-001`
- **Related Finding ID:** `CQ-001`
- **Current Implementation:** `apps/nomad_mobile/lib/ui/workspace_view.dart` is a ~650 LOC God Widget containing tablet split-pane layouts, file tree drawers, bottom sheets, and status bars in a single state object.
- **Problem:** Difficult to maintain; modifying responsive tab logic risks regressing split-pane tablet behavior.
- **Proposed Modification:** Extract sub-widgets into `apps/nomad_mobile/lib/ui/workspace/` (`WorkspaceSplitter`, `WorkspaceTabsBar`, `WorkspaceStatusBar`) as pure presentation widgets receiving state via constructors.
- **Reason:** Enforce single-responsibility principle and prevent unnecessary rebuilds.
- **Expected Benefits:** Cleaner readability, localized widget testing, reduced rebuild churn.
- **Alternatives Considered:** Keep in single file (rejected: proven maintainability bottleneck).
- **Components & Files Affected:** `apps/nomad_mobile/lib/ui/workspace_view.dart`
- **Compatibility & Regression Risks:** Must guarantee tablet split-pane divider clamping and tab persistence remain intact.
- **Testing Requirements:** `flutter test test/ui/workspace_resizable_panels_test.dart` and `test/ui/tablet_layout_regression_test.dart`.
- **Rollback Strategy:** Atomic git revert of presentation extraction.
- **Estimated Complexity:** Low-Medium.
- **Recommended Status:** **APPROVED FOR NEQ-02**

---

## Proposal CP-002: Introduce Typed Exceptions & StackTrace Logging in Build Providers
- **Proposal ID:** `CP-002`
- **Related Finding ID:** `CQ-002`
- **Current Implementation:** Cloud and companion build clients catch generic `Exception` and return fallback string errors or swallow traces.
- **Problem:** Debugging network timeouts or Codespaces token failures in production requires guessing the root cause.
- **Proposed Modification:** Introduce `BuildTransportException` capturing `statusCode`, `rawPayload`, and `StackTrace`. Capture stack traces in all provider catch blocks and forward to `NomadLogger`.
- **Reason:** Ensure failures provide actionable diagnostics without violating zero silent fallback.
- **Expected Benefits:** Instant debugging of Codespaces and Local Server connection failures.
- **Alternatives Considered:** Retain string error messages (rejected: hides socket and TLS errors).
- **Components & Files Affected:** `apps/nomad_mobile/lib/android_build/providers/*.dart`
- **Compatibility & Regression Risks:** Strictly protect **no-silent-fallback**; orchestrator error state transitions must not change.
- **Testing Requirements:** `flutter test test/android_build/providers/build_orchestrator_test.dart`.
- **Rollback Strategy:** Revert error mapper changes.
- **Estimated Complexity:** Low.
- **Recommended Status:** **APPROVED FOR NEQ-02**

---

## Proposal CP-003: Centralize File Extension and MIME-Type Resolution in nomad_core
- **Proposal ID:** `CP-003`
- **Related Finding ID:** `RD-002`
- **Current Implementation:** Extension-to-MIME switches exist in both `local_web_server.dart` and editor syntax badge helpers.
- **Problem:** Adding new file types (e.g., Markdown, SVG, JSON) requires editing multiple files; risk of out-of-sync content types in local HTTP preview.
- **Proposed Modification:** Create `NomadMimeTypes` utility in `packages/nomad_core` with canonical resolution and export it to the mobile app.
- **Reason:** Eliminate redundant lookup tables and ensure web server and editor share identical MIME awareness.
- **Expected Benefits:** Single point of modification; consistent preview behavior.
- **Alternatives Considered:** Keep separate (rejected: unneeded duplication).
- **Components & Files Affected:**
  - `packages/nomad_core/lib/utils/mime_types.dart` (new)
  - `apps/nomad_mobile/lib/server/local_web_server.dart`
- **Compatibility & Regression Risks:** Zero risk if default fallback remains `application/octet-stream`.
- **Testing Requirements:** `flutter test test/server/mf4_hardening_test.dart`.
- **Rollback Strategy:** Revert import and restore switch statements.
- **Estimated Complexity:** Very Low.
- **Recommended Status:** **APPROVED FOR NEQ-02**

---

## Proposal CP-004: Consolidate UI Theme Constants to Authoritative NomadBrand Tokens
- **Proposal ID:** `CP-004`
- **Related Finding IDs:** `RD-003`, `CQ-003`, `AF-002`
- **Current Implementation:** Ad-hoc hex values and hardcoded colors exist in custom painters alongside `NomadBrand`.
- **Problem:** Visual inconsistency across light/dark themes and tablet UI panels.
- **Proposed Modification:** Replace all raw hex literals in UI files with references to `NomadBrand` semantic tokens.
- **Reason:** Brand tokens are authoritative per MS-AL11 specifications.
- **Expected Benefits:** Unified theme consistency, streamlined dark mode rendering.
- **Alternatives Considered:** Leave ad-hoc colors (rejected: design debt).
- **Components & Files Affected:** `apps/nomad_mobile/lib/ui/`, `apps/nomad_mobile/lib/branding/`
- **Compatibility & Regression Risks:** None if tokens match exact intended hex codes.
- **Testing Requirements:** `flutter test test/branding/nomad_branding_test.dart`.
- **Rollback Strategy:** Git revert.
- **Estimated Complexity:** Low.
- **Recommended Status:** **APPROVED FOR NEQ-02**

---

## Proposal CP-005: Bounded Backoff Strategy for Build Progress Polling
- **Proposal ID:** `CP-005`
- **Related Finding ID:** `RE-001`
- **Current Implementation:** `Timer.periodic(const Duration(seconds: 1), ...)` fires continuous HTTP requests until build terminates.
- **Problem:** Drains battery and floods server with redundant status checks during long-running builds (>60 seconds).
- **Proposed Modification:** Implement bounded backoff: 1s polling for first 10s, stepping to 2s, capped at 3s. Immediate poll on terminal completion notification.
- **Reason:** Cut redundant requests by ~50% during cloud and companion builds.
- **Expected Benefits:** Reduced mobile CPU/radio power, lower cloud server load.
- **Alternatives Considered:** WebSockets (deferred to future cloud architecture phase; backoff is zero-cost immediate win).
- **Components & Files Affected:** `apps/nomad_mobile/lib/android_build/providers/cloud_build_provider.dart`
- **Compatibility & Regression Risks:** Must guarantee progress bar remains smooth and build completion is detected without lag.
- **Testing Requirements:** Mock server build lifecycle tests.
- **Rollback Strategy:** Restore fixed 1-second interval.
- **Estimated Complexity:** Low.
- **Recommended Status:** **APPROVED FOR NEQ-02**

---

## Proposal CP-006: Tune Code Editor Save Debounce & Flush-on-Dispose
- **Proposal ID:** `CP-006`
- **Related Finding ID:** `RE-002`
- **Current Implementation:** Short debounce interval commits editor buffer to SQLite during continuous typing.
- **Problem:** UI frame pacing micro-stutter on entry-level Android hardware.
- **Proposed Modification:** Adjust typing debounce window to 800ms; add explicit immediate flush in `dispose()`, tab switch, and app lifecycle pause.
- **Reason:** Maintain absolute zero-data-loss safety while removing unnecessary write cycles.
- **Expected Benefits:** Smoother 60/120fps keyboard typing experience.
- **Alternatives Considered:** Disable autosave (rejected: unacceptable data loss risk).
- **Components & Files Affected:** `apps/nomad_mobile/lib/editor/code_editor_view.dart`
- **Compatibility & Regression Risks:** Must guarantee no text is lost when user switches tabs rapidly.
- **Testing Requirements:** `flutter test test/editor/code_input_actions_test.dart` and persistence tests.
- **Rollback Strategy:** Reset debounce duration.
- **Estimated Complexity:** Low.
- **Recommended Status:** **APPROVED FOR NEQ-02**

---

## Proposal CP-007: Strongly Typed Live Diagnostic Protocol Codec
- **Proposal ID:** `CP-007`
- **Related Finding ID:** `AR-003`
- **Current Implementation:** Custom string splitting and ad-hoc JSON decoding inside `diagnostic_channel_handler.dart`.
- **Problem:** Fragile parsing if preview WebView sends unexpected console payload structures.
- **Proposed Modification:** Extract a dedicated `LiveDiagnosticCodec` with explicit schema validation, safe bounds checking, and graceful malformed payload rejection.
- **Reason:** Decouple protocol decoding from event bus dispatch.
- **Expected Benefits:** Testable isolated codec; prevents parsing crashes.
- **Alternatives Considered:** Leave embedded in channel handler (rejected: un-unit-testable).
- **Components & Files Affected:** `apps/nomad_mobile/lib/activity/diagnostic_channel_handler.dart`
- **Compatibility & Regression Risks:** Must continue passing all boundary and oversized payload tests.
- **Testing Requirements:** `flutter test test/activity/live_activity_integration_test.dart`.
- **Rollback Strategy:** Revert extraction.
- **Estimated Complexity:** Low.
- **Recommended Status:** **APPROVED FOR NEQ-02**

---

## Proposal CP-008: Formal ADR & Domain Model Unification for nomad_core
- **Proposal ID:** `CP-008` (Architectural Change Proposal)
- **Related Finding IDs:** `RD-001`, `AR-002`, `DP-002`
- **Current Implementation:** Parallel domain models exist in `packages/nomad_core/lib/models/` and `apps/nomad_mobile/lib/data/models/`.
- **Why Current Design is Insufficient:** Maintaining duplicate models for files, projects, and workspace nodes causes divergence in serialization, archive packing, and testing.
- **Proposed Architecture:** Establish `packages/nomad_core` as the sole canonical domain layer. `nomad_mobile` models will extend or directly use core entities.
- **Data & Control Flow:** `nomad_mobile` UI -> Repository Adapters -> `nomad_core` Entities -> SQLite / Archive Engine.
- **API or Contract Changes:** Yes; repository return types will align directly with `nomad_core` models.
- **Required ADR:** **ADR-004: nomad_core Domain Unification** must be authored and approved before code implementation.
- **Backward Compatibility:** SQLite database schemas must NOT be altered; adapter mappings will handle database column conversions.
- **Testing Requirements:** All 20 core tests and 456 mobile tests must remain passing.
- **Rollback Strategy:** Feature branch isolation.
- **Estimated Complexity:** High.
- **Recommended Status:** **DEFERRED — REQUIRES ADR APPROVAL BEFORE NEQ-02 SCHEDULING**

---

## Proposal CP-009: Clean Up Legacy Scripts and Experimental Workspace Directory
- **Proposal ID:** `CP-009`
- **Related Finding IDs:** `DC-001`, `DC-002`, `DP-001`
- **Current Implementation:** Standalone Companion Agent experiment remains in repository root under `experiments/`; legacy batch scripts remain in `scripts/`.
- **Problem:** Clutters repository structure, confuses static analysis discovery, slows full workspace scans.
- **Proposed Modification:** Move verified experimental spikes into an archive branch or documentation note; archive deprecated batch scripts into `docs/legacy_scripts/`.
- **Reason:** Keep production repository lean and focused on ship-quality artifacts.
- **Expected Benefits:** Cleaner developer onboarding, faster IDE indexing.
- **Alternatives Considered:** Leave indefinitely (rejected: accumulates bitrot).
- **Components & Files Affected:** `experiments/`, `scripts/`
- **Compatibility & Regression Risks:** Zero risk to shipping mobile app. Must ensure no CI workflow references deleted scripts.
- **Testing Requirements:** Re-run repo scan scripts.
- **Rollback Strategy:** Git revert.
- **Estimated Complexity:** Very Low.
- **Recommended Status:** **DEFERRED TO NEQ-02 MAINTENANCE PASS**

---

## Proposal CP-010: Explicit Preservation of Protected Capabilities
- **Proposal ID:** `CP-010` (Preservation & Non-Destruction Proposal)
- **Related Finding IDs:** `AR-001`, `RE-003`, `AF-001`
- **Implementation State:** 
  1. Strict build provider isolation without silent fallback.
  2. Bounded LiveActivity 200-event memory buffer.
  3. Offline embedded Kotlin starter generators.
- **Evaluation:** These implementations, while appearing verbose or specialized in isolation, protect critical product stability, user transparency, offline capabilities, and memory boundaries.
- **Action:** **PRESERVE UNCHANGED.** No refactoring or simplification is permitted in these areas during NEQ-02.
- **Recommended Status:** **APPROVED FOR PRESERVATION (PROTECTED)**

---
*End of Review-Ready Change Proposals.*
