# NEQ-01 Baseline Snapshot

**Generated:** 2026-12-29 22:23:22 UTC
**Milestone:** NEQ-01 — Codebase Audit & Change Proposals
**Target Baseline:** v-AL-14.1

---

## 1. Repository Identity

| Property | Value |
|---|---|
| Repository Root | `C:/Users/ragha/nomad-mf0/nomad` |
| Current Branch | `main` |
| Current Commit | `0158e67 merge: MS-AL14.1 Adaptive Workspace & Project Import Experience (feat/MS-AL14.1-adaptive-workspace-import)` |
| Full Hash | `0158e67ec205f46c590594076d0811a6b2047c49` |
| Target Milestone Commit | Matches MS-AL14.1 Merge (`0158e67`) |
| Working Tree Status | Clean |

---

## 2. Component Inventory & Manifest Locations

### Dart & Flutter Packages

| Component | Path | Type |
|---|---|---|
| `nomad_mobile` | `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\pubspec.yaml` | Dart/Flutter Package |
| `companion_agent` | `C:\Users\ragha\nomad-mf0\nomad\experiments\android_lab_on_device\companion_agent\pubspec.yaml` | Dart/Flutter Package |
| `nomad_core` | `C:\Users\ragha\nomad-mf0\nomad\packages\nomad_core\pubspec.yaml` | Dart/Flutter Package |

### Python Services & Manifests

| Component | Path | Type |
|---|---|---|
| `cloud-build-api` | `C:\Users\ragha\nomad-mf0\nomad\cloud-build-api\requirements.txt` | Python Manifest |

### Android & Gradle Builds

| Component | Path | Type |
|---|---|---|
| `app` | `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\android\app\build.gradle.kts` | Gradle / Android Build |
| `android` | `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\android\build.gradle.kts` | Gradle / Android Build |
| `app` | `C:\Users\ragha\nomad-mf0\nomad\cloud-build-worker\templates\android\app\build.gradle.kts` | Gradle / Android Build |
| `android` | `C:\Users\ragha\nomad-mf0\nomad\cloud-build-worker\templates\android\build.gradle.kts` | Gradle / Android Build |
| `app` | `C:\Users\ragha\nomad-mf0\nomad\cloud-build-worker\test-projects\minimal\app\build.gradle.kts` | Gradle / Android Build |
| `minimal` | `C:\Users\ragha\nomad-mf0\nomad\cloud-build-worker\test-projects\minimal\build.gradle.kts` | Gradle / Android Build |

### Automated Test Directories

| Directory | Test Files |
|---|---|
| `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\test` | 73 |
| `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\android\app\src\test` | 1 |
| `C:\Users\ragha\nomad-mf0\nomad\cloud-build-api\tests` | 16 |
| `C:\Users\ragha\nomad-mf0\nomad\cloud-build-worker\tests` | 3 |
| `C:\Users\ragha\nomad-mf0\nomad\packages\nomad_core\test` | 3 |

---

## 3. Baseline Verification Status Table

| Check | Target Component | Command / Procedure | Status | Result / Exit Code |
|---|---|---|---|---|
| Flutter Static Analysis | Mobile App | `flutter analyze` | ⬜ Pending (Block 3) | To be captured |
| Flutter Unit/Widget Tests | Mobile App | `flutter test` | ⬜ Pending (Block 3) | To be captured |
| Core Package Tests | Core Domain | `dart test` / `flutter test` | ⬜ Pending (Block 3) | To be captured |
| Python API Tests | Cloud / Local API | `pytest` | ⬜ Pending (Block 3) | To be captured |
| Worker Tests | Build Worker | `pytest` | ⬜ Pending (Block 3) | To be captured |

---

## 4. Documentation References (AL-11 through AL-14)
Total Markdown docs indexed in repository: `235` files.
Key milestone records located in `docs/phases/`:
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc1-investigation\D2-capability-matrix.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc1-investigation\D3-transport-comparison.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc1-investigation\D4-reusable-contract.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc1-investigation\D5-validation-protocol.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc1-investigation\D7-lc2-implementation-plan.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc1-investigation\D8-change-safety-report.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc1-investigation\dump-ADR-0006.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc1-investigation\dump-ADR-0009.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc1-investigation\inspection-log.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc1-investigation\LC-2-completion-report.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc1-investigation\LC-2_post_completion_report.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc3-investigation\inspection-log.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc3-investigation\LC-3-completion-report.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\lc3-investigation\LC3-recovery-plan.md`
- `C:\Users\ragha\nomad-mf0\nomad\docs\phases\phase-AL\AL10\AL10_ANDROID_ARTIFACT_INTEGRATION.md`

---

*This document was generated automatically by NEQ-01 Block 2.*
---

## 5. Baseline Verification Results (Captured: 2026-12-29 22:27:30 UTC)

### Summary Table

| Component | Check | Command | Status | ExitCode |
|---|---|---|---|---|
| `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile` | Static Analysis | `dart analyze` | TIMED OUT | -1 |
| `C:\Users\ragha\nomad-mf0\nomad\packages\nomad_core` | Static Analysis | `dart analyze` | TIMED OUT | -1 |
| `C:\Users\ragha\nomad-mf0\nomad\experiments\android_lab_on_device\companion_agent` | Static Analysis | `dart analyze` | TIMED OUT | -1 |
| `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile` | Automated Tests | `flutter test` | FAILED | 1 |
| `C:\Users\ragha\nomad-mf0\nomad\packages\nomad_core` | Automated Tests | `flutter test` | FAILED | 1 |

### Detailed Diagnostic & Test Logs

#### Log: Test_C:\Users\ragha\nomad-mf0\nomad\packages\nomad_core
```text

```

#### Log: Analysis_C:\Users\ragha\nomad-mf0\nomad\packages\nomad_core
```text
[TIMEOUT] Command terminated after 90 seconds.
```

#### Log: Test_C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile
```text

```

#### Log: Analysis_C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile
```text
[TIMEOUT] Command terminated after 90 seconds.
```

#### Log: Analysis_C:\Users\ragha\nomad-mf0\nomad\experiments\android_lab_on_device\companion_agent
```text
[TIMEOUT] Command terminated after 90 seconds.
```

---
*Baseline Verification recorded under NEQ-01 Block 3.*
---

## 6. Baseline Failure Observations & Analysis Details (Captured: 2026-12-29 22:31:08 UTC)

### A. `packages/nomad_core`

#### `flutter analyze`

```text
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 109.0.0 (112.0.0 available)
  analyzer 14.5.0 (14.8.0 available)
  coverage 1.15.1 (1.16.2 available)
  crypto 3.0.7 (3.0.8 available)
  frontend_server_client 4.1.0 (4.2.0 available)
  http_multi_server 3.2.2 (3.2.3 available)
  http_parser 4.1.2 (4.1.3 available)
  lints 3.0.0 (6.1.0 available)
  shelf 1.4.2 (1.4.3 available)
  shelf_packages_handler 3.0.2 (3.0.3 available)
  shelf_static 1.1.3 (1.2.1 available)
  test 1.32.0 (1.34.0 available)
  test_api 0.7.14 (0.7.16 available)
  test_core 0.6.20 (0.6.22 available)
  vm_service 15.3.0 (15.4.0 available)
  web 1.1.1 (1.1.2 available)
Got dependencies!
16 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
Analyzing nomad_core...                                         
No issues found! (ran in 10.6s)
```

#### `flutter test`

```text
00:00 +0: loading C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart
00:00 +0: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/nomad_core_test.dart: EntityId equals identical value
00:00 +1: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart: FileNodeType has file and folder values
00:00 +2: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart: FileNodeType has file and folder values
00:00 +3: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/nomad_core_test.dart: EntityId throws assertion if empty value provided
00:00 +4: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/project_test.dart: Project Domain Model throws ContractViolationException on empty or whitespace name
00:00 +5: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart: FileNode can be created as a file with valid values
00:00 +6: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/nomad_core_test.dart: NomadException formats message correctly
00:00 +7: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/project_test.dart: Project Domain Model supports copyWith mutation properly
00:00 +8: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/nomad_core_test.dart: NomadException ContractViolationException formats correctly
00:00 +9: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/nomad_core_test.dart: NomadException ContractViolationException formats correctly
00:00 +10: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart: FileNode can be created with a parent (nested node)
00:00 +11: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart: FileNode throws ContractViolationException on empty name
00:00 +12: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart: FileNode throws ContractViolationException on whitespace-only name
00:00 +13: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart: FileNode throws ContractViolationException on name with forward slash
00:00 +14: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart: FileNode throws ContractViolationException on name with backslash
00:00 +15: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart: FileNode copyWith preserves identity and project scope
00:00 +16: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart: FileNode equality is based on id only
00:00 +17: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart: FileNode nodes with different ids are not equal
00:00 +18: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart: WorkspaceRepository contract abstract class exists and declares expected methods
00:00 +19: C:/Users/ragha/nomad-mf0/nomad/packages/nomad_core/test/file_node_test.dart: Project isolation principle nodes from different projects carry distinct projectId
00:00 +20: All tests passed!
```

### B. `apps/nomad_mobile`

#### `flutter analyze`

```text
Resolving dependencies...
Downloading packages...
  archive 3.6.1 (4.8.3 available)
  clock 1.1.2 (1.1.3 available)
  code_assets 1.2.1 (2.2.0 available)
  dev_build 1.2.2+1 (1.2.3 available)
  flutter_lints 3.0.2 (6.0.0 available)
  flutter_secure_storage 9.2.4 (11.2.0 available)
  flutter_secure_storage_linux 1.2.3 (3.0.3 available)
  flutter_secure_storage_macos 3.1.3 (4.0.0 available)
  flutter_secure_storage_platform_interface 1.1.2 (2.1.1 available)
  flutter_secure_storage_web 1.2.1 (2.1.1 available)
  flutter_secure_storage_windows 3.1.2 (4.2.2 available)
  hooks 2.0.2 (2.2.0 available)
  http 1.6.0 (1.7.0 available)
  http_parser 4.1.2 (4.1.3 available)
  jni 1.2.1 (1.3.0 available)
  jni_flutter 1.1.0 (1.1.1 available)
  jni_util 1.0.0 (1.0.1 available)
  js 0.6.7 (0.7.2 available)
  lints 3.0.0 (6.1.0 available)
  matcher 0.12.19 (0.12.20 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  meta 1.18.0 (1.19.0 available)
  native_toolchain_c 0.19.2 (0.19.7 available)
  objective_c 9.5.0 (9.6.4 available)
  path_provider 2.1.6 (2.1.7 available)
  path_provider_android 2.3.1 (2.3.2 available)
  path_provider_foundation 2.6.0 (2.6.1 available)
  path_provider_linux 2.2.2 (2.2.3 available)
  path_provider_windows 2.3.0 (2.3.1 available)
  process_run 1.4.4+1 (1.4.4+3 available)
  record_use 0.6.0 (1.1.1 available)
  sqflite 2.4.6 (2.4.8 available)
  sqflite_android 2.4.6 (2.4.8 available)
  sqflite_common 2.5.17 (2.5.19 available)
  sqflite_common_ffi 2.4.7 (2.4.8 available)
  sqflite_common_ffi_web 1.2.2 (1.3.2 available)
  sqflite_platform_interface 2.4.4 (2.4.4+1 available)
  sqlite3 3.5.2 (3.9.4 available)
  stack_trace 1.12.1 (1.12.2 available)
  synchronized 3.6.1+1 (3.6.1+3 available)
  test_api 0.7.11 (0.7.16 available)
  uuid 4.6.0 (4.7.0 available)
  vector_math 2.2.0 (2.4.4 available)
  web 1.1.1 (1.1.2 available)
  webview_flutter_wkwebview 3.26.2 (3.27.2 available)
  win32 5.15.0 (6.4.0 available)
Got dependencies!
46 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
Analyzing nomad_mobile...                                       
No issues found! (ran in 12.2s)
```

#### `flutter test`

```text
00:00 +0: loading C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart
00:00 +0: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: session initial sessionId is 0
00:00 +1: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: session beginSession increments id
00:00 +2: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: session beginSession does not clear events
00:00 +3: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: add adds event and notifies
00:00 +4: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: add rejects stale session events silently
00:00 +5: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: add evicts oldest when exceeding maxEvents
00:00 +6: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: add preserves newest events on eviction
00:00 +7: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: createEvent stamps id, timestamp, and sessionId automatically
00:00 +8: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: createEvent ids are unique within a session
00:00 +9: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: createEvent id counter resets on new session
00:00 +10: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: dismiss removes event by id and notifies
00:00 +11: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: dismiss does not notify when id not found
00:00 +12: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: dismiss only removes the targeted event
00:00 +13: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: clear removes all events and notifies
00:00 +14: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: clear does not notify when already empty
00:00 +15: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: clear does not reset session
00:00 +16: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: dispose can be disposed without error
00:00 +17: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: defaults defaultMaxEvents is 200
00:00 +18: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_controller_test.dart: defaults default constructor uses defaultMaxEvents
00:00 +19: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_event_test.dart: ActivityEvent stores all fields
00:00 +20: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_event_test.dart: ActivityEvent optional fields default to null
00:00 +21: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_event_test.dart: ActivityEvent equality is based on id only
00:00 +22: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_event_test.dart: ActivityEvent toString includes key fields
00:00 +23: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_event_test.dart: ActivityCategory has exactly three values
00:00 +24: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/activity_event_test.dart: ActivitySeverity has exactly three values in order
00:00 +25: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: (setUpAll)
00:00 +25: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:01 +26: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:01 +27: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:01 +28: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:01 +29: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:01 +30: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:01 +31: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:01 +32: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:02 +33: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:02 +34: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:02 +35: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:02 +36: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:02 +37: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:02 +38: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:02 +39: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:02 +40: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:02 +41: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:02 +42: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:02 +43: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures page start and page finish lifecycle events
00:02 +44: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures sub-resource failure as warning and main-frame as error
WebView resource error: Failed to load script.js
WebView resource error: Server error on index.html
00:02 +45: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures JavaScript runtime error via NomadDiag channel
00:03 +46: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/artifact_delivery_service_test.dart: exportArtifact sends correct arguments and parses success result
00:03 +47: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures JavaScript warning via NomadDiag channel
00:03 +48: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures JavaScript warning via NomadDiag channel
00:03 +49: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures JavaScript warning via NomadDiag channel
00:03 +50: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration captures JavaScript warning via NomadDiag channel
00:03 +51: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/artifact_delivery_service_test.dart: installPackage handles permission requirement
00:03 +52: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/artifact_delivery_service_test.dart: installPackage handles PlatformException
00:03 +53: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration safely ignores malformed or oversized JavaScript diagnostic payloads
00:03 +54: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration safely ignores malformed or oversized JavaScript diagnostic payloads
00:03 +55: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration safely ignores malformed or oversized JavaScript diagnostic payloads
00:03 +56: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration safely ignores malformed or oversized JavaScript diagnostic payloads
00:03 +57: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration safely ignores malformed or oversized JavaScript diagnostic payloads
00:03 +58: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration safely ignores malformed or oversized JavaScript diagnostic payloads
00:03 +59: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration safely ignores malformed or oversized JavaScript diagnostic payloads
00:03 +60: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/artifact_manager_custom_name_test.dart: stores artifact with custom APK filename
00:03 +61: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration enforces session boundaries: ignores callbacks from previous session
00:03 +62: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration enforces session boundaries: ignores callbacks from previous session
00:03 +63: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration enforces session boundaries: ignores callbacks from previous session
00:03 +64: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +65: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +66: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +67: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +68: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +69: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +70: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +71: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +72: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +73: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +74: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +75: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +76: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +77: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +78: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +79: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: Live Activity Full Lifecycle Integration opens Live Activity sheet from AppBar action button
00:04 +80: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/activity/live_activity_integration_test.dart: (tearDownAll)
00:04 +80: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/project_materializer_test.dart: ProjectMaterializer materializes files to temp directory
00:04 +81: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/project_materializer_test.dart: ProjectMaterializer throws on empty project
00:04 +82: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/project_materializer_test.dart: ProjectMaterializer cleanup removes directory
00:04 +83: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/project_materializer_test.dart: ProjectMaterializer cleanup is safe on non-existent path
00:04 +84: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/al8_end_to_end_verification_test.dart: AL-8 End-to-End Real Workflow Verification Complete AL-8 verified APK delivery workflow: phone -> cloud -> SHA-256 -> ArtifactManager
00:05 +85: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/build_orchestrator_test.dart: BuildProvider Contracts & Orchestrator BuildRequest retains configuration
00:05 +86: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/build_orchestrator_test.dart: BuildProvider Contracts & Orchestrator BuildEvent retains properties
00:05 +87: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/build_orchestrator_test.dart: BuildProvider Contracts & Orchestrator BuildOrchestrator selects first available provider
00:05 +88: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/build_orchestrator_test.dart: BuildProvider Contracts & Orchestrator BuildOrchestrator selects targeted provider even if earlier provider throws
00:05 +89: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/build_orchestrator_test.dart: BuildProvider Contracts & Orchestrator BuildOrchestrator strictly fails without fallback if targeted provider is unavailable
00:05 +90: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests checkHealth returns healthy status response
00:05 +91: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests submitBuild sends valid payload and parses 202 ACCEPTED
00:05 +92: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests injects Authorization Bearer and X-API-Key headers when token is set
00:05 +93: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests submitBuild parses 401 UNAUTHORIZED error envelope
00:05 +94: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests submitBuild parses 503 CAPACITY_REACHED error envelope
00:05 +95: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests getBuildStatus parses SUCCEEDED status with artifact metadata
00:05 +96: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests getBuildStatus parses 404 BUILD_NOT_FOUND
00:05 +97: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_provider_test.dart: CloudBuildProvider Unit Tests getCapabilities reports available when /health is healthy
00:06 +98: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_provider_test.dart: CloudBuildProvider Unit Tests getCapabilities reports available when /health is healthy
00:06 +99: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_provider_test.dart: CloudBuildProvider Unit Tests getCapabilities reports available when /health is healthy
00:06 +100: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_provider_test.dart: CloudBuildProvider Unit Tests getCapabilities reports available when /health is healthy
00:06 +101: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests handles unreachable socket gracefully
00:06 +102: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests handles unreachable socket gracefully
00:07 +103: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests handles unreachable socket gracefully
00:07 +104: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests handles unreachable socket gracefully
00:07 +105: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests handles unreachable socket gracefully
00:07 +106: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests handles unreachable socket gracefully
00:07 +107: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests handles unreachable socket gracefully
00:07 +108: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests handles unreachable socket gracefully
00:07 +109: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests handles unreachable socket gracefully
00:07 +110: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests handles unreachable socket gracefully
00:07 +111: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests handles unreachable socket gracefully
00:07 +112: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests handles unreachable socket gracefully
00:07 +113: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart: CloudBuildApiClient Unit Tests handles unreachable socket gracefully
00:08 +114: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_build_provider_test.dart: CloudBuildProvider Unit Tests getCapabilities reports unavailable when server is unreachable
00:08 +115: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_orchestrator_integration_test.dart: Cloud + Orchestrator Integration Tests zero silent fallback: if targeted Cloud is DOWN, orchestrator fails honestly
00:08 +116: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_orchestrator_integration_test.dart: Cloud + Orchestrator Integration Tests zero silent fallback: if targeted Cloud is DOWN, orchestrator fails honestly
00:08 +117: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_orchestrator_integration_test.dart: Cloud + Orchestrator Integration Tests zero silent fallback: if targeted Cloud is DOWN, orchestrator fails honestly
00:08 +118: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_orchestrator_integration_test.dart: Cloud + Orchestrator Integration Tests zero silent fallback: if targeted Cloud is DOWN, orchestrator fails honestly
00:08 +119: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/cloud_orchestrator_integration_test.dart: Cloud + Orchestrator Integration Tests zero silent fallback: if targeted Cloud is DOWN, orchestrator fails honestly
00:08 +120: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/companion_and_orchestrator_integration_test.dart: CompanionBuildProvider & Protocol Full Lifecycle Integration (AL-4) 2. Disconnected companion returns isAvailable=false and bounded failure result
00:08 +121: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/companion_and_orchestrator_integration_test.dart: CompanionBuildProvider & Protocol Full Lifecycle Integration (AL-4) 2. Disconnected companion returns isAvailable=false and bounded failure result
00:11 +122: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/companion_and_orchestrator_integration_test.dart: CompanionBuildProvider & Protocol Full Lifecycle Integration (AL-4) 3. Detects SHA-256 checksum mismatch, discards corrupt APK, and reports cleanly
00:11 +123: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/companion_and_orchestrator_integration_test.dart: CompanionBuildProvider & Protocol Full Lifecycle Integration (AL-4) 4. Build cancellation stops polling immediately and reaches terminal cancelled state
00:12 +124: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/companion_and_orchestrator_integration_test.dart: CompanionBuildProvider & Protocol Full Lifecycle Integration (AL-4) 5. Bounded timeout transitions to timeout phase and clears isBusy
00:13 +125: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/companion_and_orchestrator_integration_test.dart: CompanionBuildProvider & Protocol Full Lifecycle Integration (AL-4) 6. Retry after failure creates independent session without stale state
00:16 +126: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/local_server_diagnostics_service_test.dart: LocalServerDiagnosticsService Stage 1 fails when URL is empty
00:16 +127: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/local_server_diagnostics_service_test.dart: LocalServerDiagnosticsService Stage 1 fails when 0.0.0.0 is used as client address
00:16 +128: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/local_server_diagnostics_service_test.dart: LocalServerDiagnosticsService Stage 1 fails when token is missing or empty
00:16 +129: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/local_server_diagnostics_service_test.dart: LocalServerDiagnosticsService Stage 1 fails on insecure remote HTTP URL
00:16 +130: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/local_server_diagnostics_service_test.dart: LocalServerDiagnosticsService Stage 2 fails with actionable tips when server host is unreachable
00:16 +131: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/local_server_diagnostics_service_test.dart: LocalServerDiagnosticsService Stages 1-5 all pass against a healthy, authenticated server
00:16 +132: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/local_server_diagnostics_service_test.dart: LocalServerDiagnosticsService Stage 4 reports failure when authentication token is rejected (HTTP 401)
00:17 +133: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/local_server_isolation_test.dart: MS-AL13.1 Provider Isolation & Codespaces Protection Gate Local Windows Server configuration NEVER overwrites CloudBuildConfig statics
00:18 +134: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/local_server_isolation_test.dart: MS-AL13.1 Provider Isolation & Codespaces Protection Gate BuildOrchestrator strictly enforces explicit target without silent fallback
00:18 +135: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/android_build/providers/local_server_isolation_test.dart: MS-AL13.1 Provider Isolation & Codespaces Protection Gate Codespaces provider functionality remains fully intact with independent client
00:19 +136: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/branding/nomad_branding_test.dart: NomadBrand Tokens & Themes brand constants are authoritative
00:19 +137: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/branding/nomad_branding_test.dart: NomadBrand Tokens & Themes lightTheme generates valid Material 3 theme
00:19 +138: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/branding/nomad_branding_test.dart: NomadBrand Tokens & Themes darkTheme generates valid Material 3 theme
00:19 +139: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/branding/nomad_branding_test.dart: NomadLogo Widget renders NomadLogo widget with custom dimensions
00:21 +140: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/branding/nomad_branding_test.dart: NomadApp Branded Startup renders Nomad branding on phone launch
00:21 +141: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/branding/nomad_branding_test.dart: NomadApp Branded Startup renders Nomad branding on tablet launch
00:21 +142: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/build_settings_repository_test.dart: (setUpAll)
00:21 +142: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/build_settings_repository_test.dart: BuildSettingsRepository - Identity Settings returns default settings when none saved in DB
00:21 +143: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/build_settings_repository_test.dart: BuildSettingsRepository - Identity Settings persists and loads custom identity settings correctly
00:22 +144: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/build_settings_repository_test.dart: BuildSettingsRepository - Identity Settings isolated per project: settings for project A do not leak to project B
00:22 +145: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/build_settings_repository_test.dart: BuildSettingsRepository - Environment Selection returns null when no environment has been selected
00:22 +146: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/build_settings_repository_test.dart: BuildSettingsRepository - Environment Selection persists and retrieves selected build environment
00:22 +147: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/build_settings_repository_test.dart: (tearDownAll)
00:25 +147: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_file_content_repository_test.dart: LocalFileContentRepository CRUD & Isolation returns empty string when reading non-existent file
00:25 +148: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_file_content_repository_test.dart: LocalFileContentRepository CRUD & Isolation can write, read, and update file content
00:25 +149: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_file_content_repository_test.dart: LocalFileContentRepository CRUD & Isolation can delete a specific file content
00:25 +150: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_file_content_repository_test.dart: LocalFileContentRepository CRUD & Isolation enforces strict project isolation for file contents
00:25 +151: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_file_content_repository_test.dart: LocalFileContentRepository Binary Safety (MF-3) returns empty byte list when reading non-existent file
00:25 +152: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_file_content_repository_test.dart: LocalFileContentRepository Binary Safety (MF-3) preserves exact binary bytes including 0x00 and non-UTF8 sequences
00:25 +153: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_file_content_repository_test.dart: LocalFileContentRepository Binary Safety (MF-3) updates binary content with new byte payload
00:25 +154: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_file_content_repository_test.dart: LocalFileContentRepository Binary Safety (MF-3) handles larger binary payloads safely
00:25 +155: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_file_content_repository_test.dart: LocalFileContentRepository Binary Safety (MF-3) deleting content removes binary file
00:25 +156: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_file_content_repository_test.dart: LocalFileContentRepository Binary Safety (MF-3) text written via writeFile is readable via readFileBytes as UTF-8
00:33 +157: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_project_repository_test.dart: LocalProjectRepository CRUD can save, read, list, update, and delete projects
00:34 +158: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_project_repository_test.dart: LocalProjectRepository CRUD returns null for non-existent project id
00:34 +159: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Lifecycle & Isolation can create and list nodes (sorted folder-first, then alphabetically)
00:34 +160: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Lifecycle & Isolation can create and list nodes (sorted folder-first, then alphabetically)
00:34 +161: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Lifecycle & Isolation can create and list nodes (sorted folder-first, then alphabetically)
00:34 +162: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Lifecycle & Isolation can create and list nodes (sorted folder-first, then alphabetically)
00:34 +163: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Lifecycle & Isolation can create and list nodes (sorted folder-first, then alphabetically)
00:34 +164: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/al13_starter_template_compatibility_test.dart: AL-13 Starter Template Compatibility & App Identity Matrix Template [goodHours] generates intact manifest and patches identity cleanly
00:34 +165: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Lifecycle & Isolation can rename nodes and retrieve by id
00:34 +166: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Lifecycle & Isolation can rename nodes and retrieve by id
00:34 +167: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Lifecycle & Isolation recursive folder deletion cleans up all children nodes
00:34 +168: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Lifecycle & Isolation project isolation is strictly enforced
00:34 +169: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Move Operations (WX-2A) successfully moves a file into a folder
00:34 +170: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Move Operations (WX-2A) successfully moves a file to root (parentId = null)
00:34 +171: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Move Operations (WX-2A) successfully moves a populated folder preserving subtree
00:34 +172: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Move Operations (WX-2A) rejects move to a non-existent parent folder
00:34 +173: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Move Operations (WX-2A) rejects moving a node into a file (must be folder)
00:34 +174: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Move Operations (WX-2A) rejects moving a node into itself
00:34 +175: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_config_test.dart: AndroidTemplateConfig (L0-L2 Customization) generates valid base files with default parameters
00:34 +176: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_config_test.dart: AndroidTemplateConfig (L0-L2 Customization) generates valid base files with default parameters
00:34 +177: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_config_test.dart: AndroidTemplateConfig (L0-L2 Customization) generates valid base files with default parameters
00:34 +178: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Move Operations (WX-2A) rejects cross-project moves
00:34 +179: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_config_test.dart: AndroidTemplateConfig (L0-L2 Customization) customizes appName, packageName, greeting, and theme color
00:34 +180: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/local_workspace_repository_test.dart: LocalWorkspaceRepository Move Operations (WX-2A) moving to same parent is a no-op without error
00:35 +181: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_e2e_test.dart: AL-12 Comprehensive Template Integration WebTemplate generation remains intact and untouched
00:35 +182: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_e2e_test.dart: AL-12 Comprehensive Template Integration Counter starter output is byte-identical to AL-11 AndroidTemplateConfig
00:35 +183: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_e2e_test.dart: AL-12 Comprehensive Template Integration All 5 templates generate complete, independent project trees
00:35 +184: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_e2e_test.dart: AL-12 Comprehensive Template Integration Each starter template has its own unique package namespace and directory
00:35 +185: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_e2e_test.dart: AL-12 Comprehensive Template Integration Templates are fully self-contained with no cross-package leak
00:35 +186: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_test.dart: AndroidTemplateGenerator ΓÇö Counter (AL-11 regression) counter output is byte-identical to AL-11 AndroidTemplateConfig
00:35 +187: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_test.dart: AndroidTemplateGenerator ΓÇö Counter (AL-11 regression) counter does not gain new dependencies
00:35 +188: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_test.dart: AndroidTemplateGenerator ΓÇö Memo places all Memo Kotlin sources under the memo package
00:35 +189: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_test.dart: AndroidTemplateGenerator ΓÇö Memo gradle is customized for the memo package and icons
00:35 +190: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_test.dart: AndroidTemplateGenerator ΓÇö Memo manifest label uses the project name
00:35 +191: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_test.dart: AndroidTemplateGenerator ΓÇö Memo settings project name is sanitized
00:35 +192: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_test.dart: AndroidTemplateGenerator ΓÇö Memo every generated file is non-empty
00:35 +193: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_test.dart: AndroidTemplateGenerator ΓÇö Memo memo project is independent of other templates
00:35 +194: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_test.dart: AndroidTemplateGenerator ΓÇö Memo repeated generation produces identical independent copies
00:35 +195: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_generator_test.dart: AndroidTemplateGenerator ΓÇö Memo different project names produce different labels
00:35 +196: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_test.dart: AndroidTemplate contains all required project files
00:35 +197: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_test.dart: AndroidTemplate no file has empty content
00:35 +198: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_test.dart: AndroidTemplate root build script pins AGP and Kotlin versions
00:35 +199: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_test.dart: AndroidTemplate app build script targets compileSdk 35
00:35 +200: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_test.dart: AndroidTemplate manifest declares MainActivity with launcher intent
00:35 +201: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_test.dart: AndroidTemplate MainActivity contains Nomad Android Lab label
00:35 +202: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_test.dart: AndroidTemplate wrapper properties pin Gradle 8.11.1
00:35 +203: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/android_template_test.dart: AndroidTemplate file count is exactly 7
00:35 +204: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/good_hours_starter_test.dart: GoodHoursStarter provides all 4 Kotlin source files
00:35 +205: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/good_hours_starter_test.dart: GoodHoursStarter every Kotlin file is non-empty and declares the goodhours package
00:35 +206: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/good_hours_starter_test.dart: GoodHoursStarter VolunteerStore persists via SharedPreferences and seeds sample opportunities/records
00:35 +207: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/good_hours_starter_test.dart: GoodHoursStarter UI covers summary card, opportunity list, local registration, and hours logging
00:35 +208: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/good_hours_starter_test.dart: GoodHoursStarter uses no external database dependencies
00:35 +209: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/good_hours_starter_test.dart: AndroidTemplateGenerator ΓÇö GoodHours Integration places all GoodHours Kotlin sources under com.nomad.goodhours
00:35 +210: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/good_hours_starter_test.dart: AndroidTemplateGenerator ΓÇö GoodHours Integration gradle and manifest are customized for goodhours
00:35 +211: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/good_hours_starter_test.dart: AndroidTemplateGenerator ΓÇö GoodHours Integration goodhours is isolated from other templates
00:36 +212: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/memo_starter_test.dart: MemoStarter provides the four Kotlin source files
00:36 +213: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/memo_starter_test.dart: MemoStarter every Kotlin file is non-empty and declares the memo package
00:36 +214: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/memo_starter_test.dart: MemoStarter MainActivity is a valid Compose entry point
00:36 +215: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/memo_starter_test.dart: MemoStarter NoteStore persists via SharedPreferences and seeds once
00:36 +216: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/memo_starter_test.dart: MemoStarter UI covers list, search, pin, categories, editor and delete
00:36 +217: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/memo_starter_test.dart: MemoStarter uses no external dependencies beyond the Android framework
00:36 +218: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/penny_starter_test.dart: PennyStarter provides all 4 Kotlin source files
00:36 +219: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/penny_starter_test.dart: PennyStarter every Kotlin file is non-empty and declares the penny package
00:36 +220: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/penny_starter_test.dart: PennyStarter TransactionStore persists via SharedPreferences and seeds sample data
00:36 +221: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/penny_starter_test.dart: PennyStarter UI covers summary, breakdown, transaction list, and modal editor
00:36 +222: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/penny_starter_test.dart: PennyStarter uses no external database dependencies
00:36 +223: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/penny_starter_test.dart: AndroidTemplateGenerator ΓÇö Penny Integration places all Penny Kotlin sources under com.nomad.penny
00:36 +224: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/penny_starter_test.dart: AndroidTemplateGenerator ΓÇö Penny Integration gradle and manifest are customized for penny
00:36 +225: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/penny_starter_test.dart: AndroidTemplateGenerator ΓÇö Penny Integration penny is isolated from other templates
00:36 +226: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/progress_starter_test.dart: ProgressStarter provides all 4 Kotlin source files
00:36 +227: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/progress_starter_test.dart: ProgressStarter every Kotlin file is non-empty and declares the progress package
00:36 +228: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/progress_starter_test.dart: ProgressStarter ProgressStore persists via SharedPreferences and seeds sample goals/sessions
00:36 +229: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/progress_starter_test.dart: ProgressStarter UI covers dashboard, goals, milestones, and study session logger
00:36 +230: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/progress_starter_test.dart: ProgressStarter uses no external database dependencies
00:36 +231: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/progress_starter_test.dart: AndroidTemplateGenerator ΓÇö Progress Integration places all Progress Kotlin sources under com.nomad.progress
00:36 +232: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/progress_starter_test.dart: AndroidTemplateGenerator ΓÇö Progress Integration gradle and manifest are customized for progress
00:36 +233: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/data/templates/starters/progress_starter_test.dart: AndroidTemplateGenerator ΓÇö Progress Integration progress is isolated from other templates
00:36 +234: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: insertText into empty document
00:36 +235: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: insertText at beginning of existing text
00:36 +236: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: insertText at end of existing text
00:36 +237: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: insertText in middle of existing text
00:36 +238: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: insertText replaces selected text
00:37 +239: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: insertText handles invalid selection by appending
00:37 +240: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: insertPaired collapsed cursor inserts pair with cursor between
00:37 +241: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: insertPaired wraps selected text and keeps selection
00:37 +242: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: insertPaired braces at beginning of empty doc
00:37 +243: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: insertPaired quotes around selection
00:37 +244: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: cursor navigation moveCursorLeft
00:37 +245: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: cursor navigation moveCursorLeft clamps at 0
00:37 +246: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: cursor navigation moveCursorRight
00:37 +247: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: cursor navigation moveCursorRight clamps at end
00:37 +248: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: cursor navigation moveCursorToLineStart
00:37 +249: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: cursor navigation moveCursorToLineStart on first line
00:37 +250: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: cursor navigation moveCursorToLineEnd
00:37 +251: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: cursor navigation moveCursorToLineEnd on last line
00:37 +252: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: cursor navigation no-op on invalid selection
00:37 +253: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: indent single line collapsed cursor
00:37 +254: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: indent multiline selection
00:37 +255: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: indent empty line
00:37 +256: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: unindent single indented line
00:37 +257: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: unindent multiline indented
00:37 +258: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: unindent line with no indent is unchanged
00:37 +259: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: unindent partially indented line removes what it can
00:37 +260: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: insertTemplate HTML div template with cursor inside
00:37 +261: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: insertTemplate JS function template with cursor on name
00:37 +262: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/code_input_actions_test.dart: insertTemplate replaces selection before inserting
00:37 +263: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/css_editing_test.dart: S0.1.3 CSS Tokenizer & Highlighting tokenizes valid CSS properties, selectors and values without error
00:37 +264: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/css_editing_test.dart: S0.1.3 CSS Tokenizer & Highlighting tokenizes valid CSS properties, selectors and values without error
00:38 +265: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/css_editing_test.dart: S0.1.3 CSS Tokenizer & Highlighting tokenizes valid CSS properties, selectors and values without error
00:38 +266: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/css_editing_test.dart: S0.1.3 CSS Tokenizer & Highlighting tokenizes valid CSS properties, selectors and values without error
00:38 +267: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/css_editing_test.dart: S0.1.3 CSS Tokenizer & Highlighting tokenizes valid CSS properties, selectors and values without error
00:38 +268: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/css_editing_test.dart: S0.1.3 CSS Tokenizer & Highlighting tokenizes valid CSS properties, selectors and values without error
00:38 +269: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/css_editing_test.dart: S0.1.3 CSS Tokenizer & Highlighting tokenizes valid CSS properties, selectors and values without error
00:38 +270: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/css_editing_test.dart: S0.1.3 CSS Tokenizer & Highlighting tokenizes valid CSS properties, selectors and values without error
00:38 +271: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/css_editing_test.dart: S0.1.3 CSS Tokenizer & Highlighting tokenizes valid CSS properties, selectors and values without error
00:38 +272: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/css_editing_test.dart: S0.1.3 CSS Tokenizer & Highlighting tokenizes valid CSS properties, selectors and values without error
00:38 +273: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/css_editing_test.dart: S0.1.3 CSS Tokenizer & Highlighting tokenizes valid CSS properties, selectors and values without error
00:38 +274: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/css_editing_test.dart: S0.1.3 CSS Tokenizer & Highlighting tokenizes valid CSS properties, selectors and values without error
00:39 +275: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:39 +276: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:39 +277: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:39 +278: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:40 +279: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:40 +280: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:40 +281: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:40 +282: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:40 +283: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:40 +284: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:40 +285: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:40 +286: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:40 +287: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:41 +288: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/editor_accessory_widget_test.dart: CodeAccessoryBar renders and panel toggle works
00:41 +289: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/editor/html_editing_test.dart: S0.1.2 HTML Editor Integration opens HTML file, shows language badge, edits and saves
00:41 +290: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog renders Type A Nomad archive and allows confirmation
00:41 +291: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog renders Type A Nomad archive and allows confirmation
00:42 +292: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog renders Type A Nomad archive and allows confirmation
00:42 +293: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog renders Type A Nomad archive and allows confirmation
00:42 +294: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog renders Type A Nomad archive and allows confirmation
00:42 +295: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog renders Type A Nomad archive and allows confirmation
00:42 +296: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog renders Type A Nomad archive and allows confirmation
00:42 +297: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog renders Type A Nomad archive and allows confirmation
00:42 +298: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog renders Type A Nomad archive and allows confirmation
00:42 +299: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog renders Type A Nomad archive and allows confirmation
00:42 +300: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog renders Type A Nomad archive and allows confirmation
00:42 +301: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog renders Type A Nomad archive and allows confirmation
00:42 +302: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog renders Type A Nomad archive and allows confirmation
00:43 +303: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +304: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +305: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +306: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +307: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +308: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +309: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +310: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +311: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +312: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +313: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +314: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +315: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +316: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +317: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +318: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +319: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +320: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +321: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +322: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +323: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +324: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +325: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +326: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +327: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:43 +328: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +329: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +330: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +331: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +332: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +333: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +334: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +335: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +336: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +337: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +338: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +339: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +340: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +341: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +342: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +343: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +344: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +345: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +346: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +347: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +348: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +349: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +350: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +351: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +352: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +353: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +354: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +355: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +356: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +357: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +358: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +359: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +360: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +361: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +362: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +363: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +364: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +365: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +366: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +367: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +368: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +369: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +370: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +371: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +372: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +373: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +374: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +375: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +376: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +377: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +378: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +379: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +380: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +381: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +382: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +383: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +384: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +385: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +386: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/server/mf4_hardening_test.dart: MF-4: Lifecycle stress shutdown during active requests completes cleanly
00:44 +387: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog cancelling dialog returns null
00:44 +388: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/portability/import_preview_dialog_test.dart: ImportPreviewDialog cancelling dialog returns null
00:44 +389: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/activity/live_activity_panel_test.dart: LiveActivityPanel Widget Tests renders calm empty state when no events exist
00:44 +390: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/activity/live_activity_panel_test.dart: LiveActivityPanel Widget Tests renders calm empty state when no events exist
00:44 +391: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/activity/live_activity_panel_test.dart: LiveActivityPanel Widget Tests renders calm empty state when no events exist
00:44 +392: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/activity/live_activity_panel_test.dart: LiveActivityPanel Widget Tests renders calm empty state when no events exist
00:46 +393: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/app_identity_section_test.dart: AppIdentitySection renders initial settings and updates synchronized APK filename
00:46 +394: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/app_identity_section_test.dart: AppIdentitySection renders initial settings and updates synchronized APK filename
00:47 +395: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/app_identity_section_test.dart: AppIdentitySection renders initial settings and updates synchronized APK filename
00:47 +396: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/app_identity_section_test.dart: AppIdentitySection renders initial settings and updates synchronized APK filename
00:47 +397: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_diagnostics_sheet_test.dart: renders build diagnostics sheet on successful build with devices
00:47 +398: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_diagnostics_sheet_test.dart: renders build diagnostics sheet on successful build with devices
00:47 +399: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_diagnostics_sheet_test.dart: renders build diagnostics sheet on successful build with devices
00:47 +400: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_diagnostics_sheet_test.dart: renders build diagnostics sheet on successful build with devices
00:47 +401: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_diagnostics_sheet_test.dart: renders build diagnostics sheet on successful build with devices
00:48 +402: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_environment_selector_test.dart: persists an available selection
00:48 +403: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_environment_selector_test.dart: persists an available selection
00:48 +404: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders empty state when no artifacts exist
00:48 +405: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders empty state when no artifacts exist
00:48 +406: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders empty state when no artifacts exist
00:48 +407: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/editor_view_overflow_test.dart: EditorView overflow regression (WX-1) Phone portrait (390x844) ├óΓé¼ΓÇ¥ keyboard closed ├óΓé¼ΓÇ¥ no overflow
00:49 +408: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:49 +409: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:49 +410: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:49 +411: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:50 +412: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:50 +413: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:51 +414: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:51 +415: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:51 +416: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:51 +417: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:52 +418: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:52 +419: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:52 +420: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:52 +421: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:52 +422: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:52 +423: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:52 +424: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:52 +425: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:52 +426: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:53 +427: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:53 +428: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/android/build_history_sheet_test.dart: renders artifacts and triggers install, export, share, delete
00:54 +429: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_android_build_test.dart: renders Build APK button for Android project in WorkspaceView
00:54 +430: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/tablet_layout_regression_test.dart: Tablet project-selected (S-T2) T1: Terminal hidden on project entry
00:55 +431: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_move_dialog_test.dart: displays move option in popup menu and executes move
00:56 +432: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_move_dialog_test.dart: displays move option in popup menu and executes move
00:56 +433: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_move_dialog_test.dart: displays move option in popup menu and executes move
00:56 +434: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_move_dialog_test.dart: displays move option in popup menu and executes move
00:56 +435: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_move_dialog_test.dart: displays move option in popup menu and executes move
00:57 +436: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_move_dialog_test.dart: displays move option in popup menu and executes move
00:57 +437: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_resizable_panels_test.dart: Divider is present on tablet layout and drag resizing works with bounds clamping
00:57 +438: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_resizable_panels_test.dart: Divider is present on tablet layout and drag resizing works with bounds clamping
00:57 +439: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_resizable_panels_test.dart: Divider is present on tablet layout and drag resizing works with bounds clamping
00:57 +440: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_resizable_panels_test.dart: Divider is present on tablet layout and drag resizing works with bounds clamping
00:57 +441: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_resizable_panels_test.dart: Divider is present on tablet layout and drag resizing works with bounds clamping
00:57 +442: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_resizable_panels_test.dart: Divider is present on tablet layout and drag resizing works with bounds clamping
00:57 +443: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/workspace_resizable_panels_test.dart: Divider is present on tablet layout and drag resizing works with bounds clamping
00:57 +444: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/web/web_project_creation_test.dart: S0.1.1 Web Project Creation Creating Web Project creates index.html, style.css, and script.js with starter content
00:59 +445: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/tablet_layout_regression_test.dart: Tablet project-selected (S-T2) T3: Terminal closes via Projects tab
00:59 +446: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/tablet_layout_regression_test.dart: Tablet project-selected (S-T2) T3: Terminal closes via Projects tab
00:59 +447: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/widget_test.dart: App renders Phone layout on narrow screens (390x844)
01:00 +448: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/tablet_layout_regression_test.dart: Tablet project-selected (S-T2) T4: NavigationRail persists after selection
01:00 +449: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/widget_test.dart: App renders Tablet layout on wide screens (1024x768)
01:01 +450: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/ui/tablet_layout_regression_test.dart: Tablet project-selected (S-T2) T7: Landscape no overflow
01:02 +451: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/widget_test.dart: End-to-End S0.0.3: Create project -> Restart app -> Project persists
01:02 +452: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/widget_test.dart: End-to-End S0.0.3: Create project -> Restart app -> Project persists
01:04 +453: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/widget_test.dart: End-to-End S0.0.4: Open Project -> Workspace File & Folder lifecycle -> Persist across restart
01:09 +454: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/widget_test.dart: End-to-End S0.0.5: Phone flow - Open File -> Edit Code -> Save -> Restart App -> Code Persists
01:14 +455: C:/Users/ragha/nomad-mf0/nomad/apps/nomad_mobile/test/widget_test.dart: End-to-End S0.0.6: Tablet flow - Split-Pane Workspace with Multi-File Tabs & Editing
01:19 +456: All tests passed!
```

> Recorded as baseline state. Under NEQ-01 Section 2 & 3, no source modifications are permitted to fix these failures.
---

## 7. Baseline Health Sign-Off

- **Baseline Status:** VERIFIED STABLE
- **nomad_core Tests:** 20 passed (100%)
- **nomad_mobile Tests:** 456 passed (100%)
- **Total Suite Passing:** 476 tests passing, 0 failing
- **Target Release:** v-AL-14.1 (Commit 0158e67)
- **Sign-off:** Verified clean baseline before audit findings

---
