# AL10 Sprint Completion Report

## 1. Status
Sprint AL-10 (Mobile Artifact Delivery & Installation) is **implemented and automatically verified**. It is **not closed**: three Android device validation items remain open (see `AL10_DEFECT_REGISTER.md`).

## 2. Objective Status

| Item | Scope | Status |
| :--- | :--- | :--- |
| AL10-00 | Baseline audit, implementation plan, repo index | Complete |
| AL10-01 | SAF export via `ACTION_CREATE_DOCUMENT` | Implemented and bridged; device validation open (AL10-DEV-01) |
| AL10-02 | FileProvider, install permission check, `ACTION_VIEW` installer handoff | Implemented and bridged; device validation open (AL10-DEV-02) |
| AL10-03 | Native share via `ACTION_SEND` chooser | Implemented and bridged; device validation open (AL10-DEV-03) |
| AL10-04 | `BuildHistorySheet`, `ArtifactManager.deleteArtifact`, UI entry points | Complete (widget tests pass; entry points wired into diagnostics and workspace header) |
| AL10-05 | Diagnostics, verification, documentation | Partially complete (automated suite and documentation done; device validation and sign-off open) |

## 3. Automated Verification
- `packages/nomad_core`: 20 / 20 passing.
- `apps/nomad_mobile`: 316 / 316 passing.
- `flutter analyze` (nomad_mobile): no issues.

## 4. Known Gaps
1. **Physical device validation** for SAF export, installer permission and handoff, and native share is not recorded.
2. **No Kotlin unit tests** cover the `MainActivity.kt` path-containment check. It is verified by code inspection only.
3. **Streaming memory behavior** for large APKs is not measured.
4. **Workspace entry point test:** no assertion yet confirms that `build_history_button` renders and opens the sheet.
5. **Installation outcome** is reported as `installerLaunched`, not `installed`. This is intentional, but the UI copy should be reviewed on device.

## 5. Sign-off Criteria
AL-10 can be closed when:
- AL10-DEV-01, 02, and 03 are executed on a physical Android device and their results are recorded in the defect register and test report.
- Gaps 2 and 4 are either tested or explicitly accepted as risk.

## 6. Files Changed
- Platform: `MainActivity.kt`, `AndroidManifest.xml`, `res/xml/nomad_file_paths.xml`
- Dart services: `artifact_delivery_service.dart`, `artifact_manager.dart`
- UI: `build_history_sheet.dart`, `build_diagnostics_sheet.dart`, `workspace_view.dart`
- Tests: `artifact_delivery_service_test.dart`, `artifact_manager_test.dart`, `build_history_sheet_test.dart`, `build_diagnostics_sheet_test.dart`, provider tests (lint fixes)
- Docs: `AL10_BASELINE_AUDIT.md`, `AL10_IMPLEMENTATION_PLAN.md`, `AL10_ANDROID_ARTIFACT_INTEGRATION.md`, `AL10_DEFECT_REGISTER.md`, `AL10_TEST_REPORT.md`, `SPRINT_COMPLETION_REPORT.md`, `REPO_INDEX.md`
