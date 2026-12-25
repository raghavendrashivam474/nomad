# AL-14 · Defect Register

- **Sprint**: AL-14 (Project Portability & Workspace Reliability)
- **Baseline**: v-AL-13.1 (`6ac18a2`)
- **Status**: ACTIVE CHRONOLOGICAL LOG

| Defect ID | Workstream | Discovery Phase | Description | Root Cause | Status | Resolved In |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **DEF-AL14-001** | PZ | AL14-PZ1 | Dart syntax errors during unit test compilation (`String starting with ' must end with '`, stripped identifiers `Nomad-project`, `null`) | PowerShell double-quoted here-string (`@" ... "@`) expanded Dart template strings (`$...`, `${...}`) and escaped backticks (`` ` `` / `\n`) | RESOLVED | Block 10 |
| **DEF-AL14-002** | PZ | AL14-PZ3 | Compilation errors in `ProjectArchiveService` (`static_access_to_instance_member`, `undefined_named_parameter`, `argument_type_not_assignable`) | Static invocations and parameter mismatches against `ArchiveImporter` (`importProject` instance method) and `ArchiveExporter` (`ExportSnapshotResult.zipBytes` instance method) | RESOLVED | Block 15 |
| **DEF-AL14-003** | PZ | AL14-PZ4 | Compilation errors in `ImportPreviewDialog` (`undefined_getter uncompressedBytes`, `undefined_getter sensitiveWarnings`, `undefined_getter space6 / space2`) | Mismatched property names against `ArchiveInspectionResult` (`uncompressedByteSize` / `formattedSize` vs `uncompressedBytes`, `warnings` vs `sensitiveWarnings`) and non-existent spacing constants in `NomadBrand` | RESOLVED | Block 16 |
| **DEF-AL14-004** | PZ | AL14-PZ5 | Compilation error in `WorkspaceView` (`undefined_method deleteFolderRecursive`) and deprecated `RadioListTile.onChanged` warnings | Manual reconstruction of move/delete dialogs diverged from baseline `6ac18a2` structure | RESOLVED | `WorkspaceView` baseline restoration |
| **DEF-AL14-005** | PZ | AL14-PZ6 | Horizontal layout overflow (`RenderFlex overflowed by 102px / 10px on the right`) in `ImportPreviewDialog` | Unconstrained `Text` widgets inside `Row` in `_buildSummaryRow` and sensitive warning header | RESOLVED | `ImportPreviewDialog` `Flexible`/`Expanded` constraints |
| **DEF-AL14-006** | PZ | AL14-PZ7 | Compilation failures in `project_archive_service_test.dart` (`missing_concrete_implementation`, `override_on_non_overriding_member`, `undefined_method EntityId.generate`) | Mismatched method signatures on test fake `_InMemoryContentRepo` (`deleteFile` vs `deleteContent`) and invalid invocation of non-existent `EntityId.generate()` | RESOLVED | `test/portability/project_archive_service_test.dart` |
| **DEF-AL14-007** | PZ | AL14-PZ7 | Test runtime failures in `ProjectArchiveServiceTest` (`MissingPluginException` for `path_provider` and `NomadException: Cannot export empty project`) | Unmocked `plugins.flutter.io/path_provider` channel in test runner and exporting projects without workspace nodes | RESOLVED | `test/portability/project_archive_service_test.dart` |
| **DEF-AL14-008** | PZ | AL14-PZ7 | Static analyzer warnings/lints (`unnecessary_dev_dependency` and `prefer_const_constructors` in portability modules) | Redundant `archive` in `dev_dependencies` and omitted `const` specifiers on immutable exceptions and test `EntityId` instances | RESOLVED | `pubspec.yaml`, `archive_exporter.dart`, `archive_importer.dart`, `archive_exporter_test.dart` |
| **DEF-AL14-009** | WR | AL14-WR1 | Scripted string replacement failure (`oldFinally not found`) during `AndroidBuildController` update | Inaccurate assumption of a `finally` block in `startBuild()`, which actually used distinct `try` return and `catch` fallback return paths | RESOLVED | Targeted multi-point replacement in `android_build_controller.dart` |

### DEF-AL14-010: Test Harness Compilation Errors in `workspace_responsive_header_test.dart`
- **Severity**: Moderate (Test Harness / Build Failure)
- **Workstream**: WR (Workspace Reliability)
- **Component**: `test/ui/workspace_responsive_header_test.dart`
- **Root Cause**: The test imported non-existent path `package:nomad_mobile/domain/...` instead of `package:nomad_core/nomad_core.dart` and instantiated `WorkspaceView` with non-existent parameters (`projectRepository`, `fileNodeRepository`) instead of `workspaceRepository` and `contentRepository`.
- **Status**: VERIFIED
- **Resolution**: Updated test harness to import `package:nomad_core/nomad_core.dart` and implement `WorkspaceRepository` and `FileContentRepository` fakes matching `workspace_android_build_test.dart`.

### DEF-AL14-010 (Follow-up): Test Harness Import Paths and Fake Setup for `BuildEnvironmentState`
- **Severity**: Moderate (Test Harness Failure)
- **Workstream**: WR (Workspace Reliability)
- **Component**: `test/ui/workspace_responsive_header_test.dart`
- **Root Cause**: The test referenced incorrect package paths for `build_environment_state.dart` and `build_provider.dart` (missing `/providers/` directory).
- **Status**: VERIFIED
- **Resolution**: Corrected import paths to `package:nomad_mobile/android_build/providers/build_environment_state.dart` and `package:nomad_mobile/android_build/providers/build_provider.dart`. Implemented `_FakeBuildEnvironmentState extends ChangeNotifier implements BuildEnvironmentState`. All 4 responsive header tests pass; full suite 448/448 green.

### DEF-AL14-011: `pumpAndSettle` Timeout During Active Build Animation in Header Test
- **Severity**: Moderate (Test Harness / Timeout Failure)
- **Workstream**: WR (Workspace Reliability)
- **Component**: `test/ui/workspace_responsive_header_test.dart`
- **Root Cause**: Setting `buildController.setBusy(true)` renders a continuous `CircularProgressIndicator` in the `AppBar`. Calling `tester.pumpAndSettle()` times out because the progress indicator animation never settles.
- **Status**: VERIFIED
- **Resolution**: Replaced `await tester.pumpAndSettle()` with `await tester.pump()` while the busy-state `CircularProgressIndicator` is mounted; `pumpAndSettle` resumed after busy state cleared. Lock/unlock test passes.

### DEF-AL14-012: Primary Action `add_folder_button` Inadvertently Folded into Overflow Menu
- **Severity**: Moderate (UI Regression / Action Availability)
- **Workstream**: WR (Workspace Reliability)
- **Component**: `lib/ui/workspace_view.dart`
- **Root Cause**: `add_folder_button` was conditioned on `if (!isCompact)` in the `AppBar` actions list. On standard mobile/test logical widths (< 480px, such as default test DPR 3.0 at 267px logical width), `add_folder_button` was hidden from the header, violating the sprint requirement to preserve primary actions (`build_apk_button`, `add_folder_button`, `add_file_button`) and breaking existing E2E tests in `widget_test.dart`.
- **Status**: VERIFIED
- **Resolution**: Removed `!isCompact` filter from `add_folder_button` so it remains a permanent primary action. Overflow menu now only folds secondary Android build actions (`history`, `diagnostics`). Full suite 448/448 green, `flutter analyze` zero issues.