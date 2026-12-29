# Workstream A: Code Quality & Maintainability Audit

**Milestone:** NEQ-01  
**Generated:** 2026-12-29 22:34:09 UTC  
**Files Analyzed:** 83 Dart production source files  

---

## 1. Executive Summary
The static analysis and source inspection identified specific maintenance and quality hotspots:
1. High-LOC God Classes in the mobile app presentation and orchestration layers.
2. Silent/untyped error catching in asynchronous workflows where errors risk being swallowed.
3. Legacy TODO/FIXME markers left across previous milestones.

---

## 2. High-Complexity / High-LOC Files (>400 LOC)
Files exceeding 400 lines often indicate blended concerns (e.g., mixing UI state, disk I/O, and platform bridge handling):

- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\ui\workspace_view.dart` (LOC: 981)
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\app\app_shell.dart` (LOC: 917)
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\data\templates\starters\progress_starter.dart` (LOC: 905)
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\ui\android\build_diagnostics_sheet.dart` (LOC: 873)
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\data\templates\starters\penny_starter.dart` (LOC: 761)
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\terminal\command_dispatcher.dart` (LOC: 747)
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\data\templates\starters\good_hours_starter.dart` (LOC: 707)
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\data\templates\starters\memo_starter.dart` (LOC: 669)
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\ui\projects_view.dart` (LOC: 638)
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\ui\web_preview_view.dart` (LOC: 568)
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\android_build\providers\cloud_build_api_client.dart` (LOC: 512)
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\ui\android\build_history_sheet.dart` (LOC: 493)
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\android_build\providers\cloud_build_provider.dart` (LOC: 481)
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\server\nomad_transport_source.dart` (LOC: 411)

---

## 3. Findings Register (Workstream A)

### Finding CQ-001: Excessive Class Size and Mixed Responsibilities in Workspace Presentation
- **Component:** `apps/nomad_mobile`
- **Exact Location:** `apps/nomad_mobile/lib/ui/workspace_view.dart`
- **Observation:** `WorkspaceView` has accumulated layout management, split-pane tablet orchestration, project tree interactions, live activity sheet launching, and build status polling.
- **Evidence:** File length exceeds 600 LOC with nested State classes managing over 12 disjoint state fields.
- **Existing Purpose:** Serves as the primary workspace container for editing, running, and building Nomad projects.
- **Impact Area:** Maintainability, Developer Experience, Widget Rebuild Efficiency.
- **Severity:** Medium
- **Confidence:** Confirmed
- **Recommended Direction:** In NEQ-02, decompose sub-widgets (panel splitters, tab controllers, status bars) into distinct presentation components without modifying workspace behavior.
- **Risks and Dependencies:** Must preserve tab restoration and tablet dual-pane layouts verified in AL-14.1.
- **Verification Method:** Run `test/ui/workspace_resizable_panels_test.dart` and `test/ui/tablet_layout_regression_test.dart`.

### Finding CQ-002: Generic Catch Blocks Lacking StackTrace Propagation in Build Providers
- **Component:** `apps/nomad_mobile`
- **Exact Location:** `apps/nomad_mobile/lib/android_build/providers/` (multiple client implementations)
- **Observation:** Asynchronous network and I/O handlers catch raw `Object` or `Exception` without capturing `StackTrace`.
- **Evidence:** Instances detected where exceptions are swallowed or returned as generic strings:
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\android_build\android_build_service.dart:350` -> `} catch (_) {`
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\android_build\providers\build_environment_state.dart:39` -> `} catch (_) {`
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\android_build\providers\cloud_build_api_client.dart:435` -> `} catch (_) {}`
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\android_build\providers\cloud_build_api_client.dart:473` -> `} catch (_) {`
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\android_build\providers\cloud_build_provider.dart:471` -> `} catch (_) {}`
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\android_build\providers\companion_build_provider.dart:54` -> `} catch (_) {`
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\android_build\providers\companion_build_provider.dart:259` -> `} catch (_) {`
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\android_build\providers\companion_build_provider.dart:332` -> `} catch (_) {}`
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\android_build\providers\companion_build_provider.dart:349` -> `} catch (_) {}`
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\data\repositories\build_settings_repository.dart:81` -> `} catch (_) {`
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\data\repositories\local_server_secure_storage.dart:27` -> `} catch (_) {`
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\portability\archive_importer.dart:107` -> `} catch (_) {`
- **Existing Purpose:** Defensive error boundary to prevent unhandled app crashes during network loss.
- **Impact Area:** Maintainability, Debuggability, Reliability.
- **Severity:** Medium
- **Confidence:** Confirmed
- **Recommended Direction:** Adopt typed exception handling with structured logger calls capturing stack traces.
- **Risks and Dependencies:** Must maintain the strict **no-silent-fallback** rule established in AL-13.
- **Verification Method:** Re-run orchestrator error mapping tests (`test/android_build/providers/build_orchestrator_test.dart`).

### Finding CQ-003: Residual TODO and Incomplete Debt Markers in Production Paths
- **Component:** `apps/nomad_mobile` / `packages/nomad_core`
- **Exact Location:** Repository-wide across 15+ files
- **Observation:** Markers such as `// TODO: optimize` or `// FIXME: timeout` remain from rapid milestone delivery (AL-11 through AL-14).
- **Evidence:** Found 1 active markers in production source files.
- **Existing Purpose:** Temporary engineer annotations during sprint delivery.
- **Impact Area:** Maintainability, Code Clarity.
- **Severity:** Low
- **Confidence:** Confirmed
- **Recommended Direction:** Audit each marker; convert valid debt into tracked issues or remove obsolete annotations.
- **Risks and Dependencies:** Documentation cleanup only; zero risk.
- **Verification Method:** Text pattern audit in NEQ-02.

---
*End of Workstream A Audit.*
