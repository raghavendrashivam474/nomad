# Engineering Handover & Post-Sprint Technical Report: Sprint AL-10

**To:** Senior Engineering Team / Tech Lead  
**From:** Mobile Systems & Platform Engineering  
**Branch:** `feature/AL10-mobile-artifact-delivery` (Baseline: `12d7be1` / `v-AL-9`)  
**Sprint Scope:** Complete Mobile Artifact Delivery & Installation (Android)  
**Status:** **Implemented & Fully Verified via Automated Suite (Physical Device Handoff Open)**

---

## 1. Executive Summary & Architectural Decisions

Sprint AL-10 delivers the complete on-device artifact lifecycle for Nomad on Android: **SAF (Storage Access Framework) Export**, **Native APK Installation via AndroidX FileProvider**, **Native Share Sheet Integration**, and **Build History / Artifact Management UI**.

### Architectural Constraints & Invariants
1. **Zero New Third-Party Dependencies:** No third-party packages (`open_file`, `share_plus`, `permission_handler`) were added. All OS capabilities are built directly on native Android APIs (Kotlin) bridged to Flutter over a dedicated platform channel: `com.nomadlab.nomad_mobile/artifact_delivery`.
2. **Path Containment Security:** Path traversal attacks (`../`) are neutralized at two independent boundaries:
   - **Dart (`ArtifactManager.deleteArtifact`):** Validates that canonical target paths reside strictly inside the project's subfolder using `path.isWithin(projectDirPath, filePath)`.
   - **Kotlin (`MainActivity.kt`):** Enforces that all file paths resolved for `FileProvider` or SAF streaming are canonicalized and prefixed with `context.cacheDir.canonicalPath + "/nomad_builds"`. Unauthorized paths reject immediately with an `ILLEGAL_PATH` exception.
3. **Bounded-Buffer Streaming:** Large APKs (50MB–200MB+) are never buffered into heap memory. SAF export operates over a bounded 64 KB buffer between `FileInputStream` and `ContentResolver.openOutputStream`.
4. **Honest Lifecycle State Machine:** Package installation intent dispatch (`ACTION_VIEW`) reports `installerLaunched` rather than falsely marking an artifact as "installed", maintaining honest domain state when handing execution to the Android Package Manager.

---

## 2. What Was Implemented & How

```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                                     FLUTTER LAYER                                      │
│                                                                                        │
│  ┌───────────────────────┐   ┌──────────────────────────┐   ┌───────────────────────┐  │
│  │     WorkspaceView     │───▶   BuildDiagnosticsSheet  │───▶   BuildHistorySheet   │  │
│  │  (App Bar Entry Pt)   │   │  (Header Navigation Icon)│   │  (Artifact Lifecycle) │  │
│  └───────────────────────┘   └──────────────────────────┘   └───────────┬───────────┘  │
│                                                                         │              │
│                                                     ┌───────────────────┴───────────┐  │
│                                                     │    ArtifactDeliveryService    │  │
│                                                     │   (Platform Channel Bridge)   │  │
│                                                     └───────────────┬───────────────┘  │
└─────────────────────────────────────────────────────────────────────┼──────────────────┘
                                                                      │ MethodChannel
┌─────────────────────────────────────────────────────────────────────┼──────────────────┐
│                                     ANDROID NATIVE                  │                  │
│                                                     ┌───────────────▼───────────────┐  │
│                                                     │        MainActivity.kt        │  │
│                                                     └───────┬───────┬───────┬───────┘  │
│                                                             │       │       │          │
│                      ┌──────────────────────────────────────┘       │       └─────┐    │
│                      ▼                                              ▼             ▼    │
│            ACTION_CREATE_DOCUMENT                           ACTION_VIEW       ACTION_  │
│             (SAF 64KB Streaming)                         (FileProvider URI)    SEND    │
│                      │                                              │             │    │
│                      ▼                                              ▼             ▼    │
│             User-Chosen Storage                              PackageInstaller  Share   │
│                 (Downloads/SD)                               System Dialog     Sheet   │
└────────────────────────────────────────────────────────────────────────────────────────┘
```

### 2.1 Native Platform Layer (`apps/nomad_mobile/android/`)
- **`res/xml/nomad_file_paths.xml`**: Defined restricted FileProvider XML paths mapped to `<cache-path name="nomad_builds" path="nomad_builds/" />`.
- **`AndroidManifest.xml`**: Added `android.permission.REQUEST_INSTALL_PACKAGES` and declared `androidx.core.content.FileProvider` with authority `com.nomadlab.nomad_mobile.fileprovider`.
- **`MainActivity.kt`**: Handled four platform methods on channel `com.nomadlab.nomad_mobile/artifact_delivery`:
  1. `exportArtifact`: Launches `ACTION_CREATE_DOCUMENT` with MIME `application/vnd.android.package-archive`. Upon user URI selection, streams bytes from cache to destination via bounded I/O buffers.
  2. `installPackage`: Calls `packageManager.canRequestPackageInstalls()`. If false, returns `permissionRequired`. If true, wraps the APK in a FileProvider `content://` URI and dispatches `ACTION_VIEW` with `FLAG_GRANT_READ_URI_PERMISSION | FLAG_ACTIVITY_NEW_TASK`.
  3. `shareArtifact`: Generates a FileProvider URI and invokes `Intent.createChooser` with `ACTION_SEND` and `application/vnd.android.package-archive` MIME type.
  4. `canRequestPackageInstalls` / `openInstallPermissionSettings`: Checks unknown source authority and launches `ACTION_MANAGE_UNKNOWN_APP_SOURCES` targeting `package:com.nomadlab.nomad_mobile`.

### 2.2 Dart Domain & Service Layer (`lib/android_build/`)
- **`artifact_delivery_service.dart`**: Abstract interface and `MethodChannelArtifactDeliveryService` implementation. Maps native string payloads to structured Dart enums: `InstallOutcome` (`installerLaunched`, `permissionRequired`, `failed`), `ExportOutcome` (`exported`, `cancelled`, `failed`), and `ShareOutcome` (`shared`, `cancelled`, `failed`).
- **`artifact_manager.dart`**: Implemented `deleteArtifact({required EntityId projectId, required String filePath})`. Enforces that the file path is canonical and strictly contained within `_getProjectDir(projectId)`.

### 2.3 User Interface Layer (`lib/ui/`)
- **`build_history_sheet.dart`**: Full-featured modal bottom sheet rendering stored builds per project with human-readable timestamps, formatted file sizes (KB/MB), and a "LATEST" badge for the newest build.
  - Action buttons: **Install**, **Export**, **Share**, **Delete**.
  - Delete flow triggers an `AlertDialog` confirmation with project-scoped unlinking.
  - Empty, loading, and missing-file (corrupted storage) defensive states.
- **`build_diagnostics_sheet.dart`**: Added `open_build_history_button` in the sheet header when an active project ID is present.
- **`workspace_view.dart`**: Added `build_history_button` in the app bar alongside diagnostics for immediate history retrieval.

---

## 3. Problems Encountered & Root-Cause Mitigations

### Problem 1: PowerShell Interpolation Corrupting Dart & Kotlin Source Code
- **Symptom:** During automated file generation via PowerShell scripts, variables such as `$projectDirPath`, `$filePath`, and `$e` were treated as PowerShell variables and expanded into empty strings (e.g., `p.isWithin(\, \)`).
- **Root Cause:** Double-quoted PowerShell here-strings (`@" ... "@`) execute variable interpolation before writing to disk.
- **Mitigation:**
  1. Repaired all corrupted string interpolations surgically.
  2. Enforced a repository-wide standard: **All code generation scripts must strictly use single-quoted verbatim here-strings (`@' ... '@`)**, which bypass the PowerShell parser and preserve Dart/Kotlin syntax intact.

---

### Problem 2: Widget Test `pumpAndSettle()` Timeouts under `FakeAsync`
- **Symptom:** `build_history_sheet_test.dart` hung indefinitely and threw:
  ```
  ══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞════════════════════════════════════
  The following assertion was thrown running a test:
  pumpAndSettle timed out
  ```
- **Root Cause:**
  `BuildHistorySheet.initState()` invokes `_loadArtifacts()`, which executes real asynchronous filesystem calls (`Directory.list` and `File.stat`). Flutter's `testWidgets` executes within a `FakeAsync` zone.
  1. Real `dart:io` events only progress when the test framework yields execution to the underlying Dart VM event loop via `tester.runAsync()`.
  2. Because `_loadArtifacts()` was blocked waiting on I/O microtasks that never ran under a pure `pumpAndSettle()`, `_isLoading` remained `true`.
  3. The active `CircularProgressIndicator` scheduled continuous animation frames, causing `pumpAndSettle()` to time out waiting for an idle tree that could never settle.
- **Mitigation:**
  Implemented a custom test settle helper (`settleRealIo`) that alternates real-event-loop execution windows with fake-clock frame advancing:
  ```dart
  Future<void> settleRealIo(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 40));
      });
      await tester.pump(const Duration(milliseconds: 50));
    }
  }
  ```
  Pre-pump file creation and cleanup operations were also wrapped in `tester.runAsync()`.

---

### Problem 3: Asynchronous Unlinking Race Condition in Delete Flow
- **Symptom:** The delete-and-reload test expectation failed:
  ```
  Expected: exactly one matching candidate ("No build artifacts yet")
  Actual: Found 0 widgets with text "No build artifacts yet"
  ```
- **Root Cause:** In `BuildHistorySheet._deleteArtifact`, after calling `deleteArtifact()`, `_loadArtifacts()` was invoked without `await`. The test's pump completed before the asynchronous file reload set state, leaving stale artifact widgets in the tree.
- **Mitigation:**
  1. Updated `_deleteArtifact` in `build_history_sheet.dart` to explicitly `await _loadArtifacts()`.
  2. Ensured `settleRealIo` pumped sufficient frames to process state propagation and teardown of the confirmation dialog.

---

### Problem 4: Dart Analyzer Linter Findings
- **Symptom:** `flutter analyze` reported 8 issues (unused imports and `prefer_const_constructors` in touched provider test suites).
- **Root Cause:** Residual non-const constructor invocations and legacy imports in `cloud_build_provider_test.dart` and `al8_end_to_end_verification_test.dart`.
- **Mitigation:** Removed all unused imports and marked constructor calls with `const`. Analysis now returns: **`No issues found!`**.

---

## 4. Verification Matrix & Current Test Status

| Component / Layer | Test File | Test Cases | Status |
| :--- | :--- | :---: | :---: |
| **Delivery Service Channel Bridge** | `test/android_build/artifact_delivery_service_test.dart` | 10 | **PASS** |
| **Artifact Manager Path Scoping** | `test/android_build/artifact_manager_test.dart` | 6 | **PASS** |
| **Build History Sheet UI Lifecycle** | `test/ui/android/build_history_sheet_test.dart` | 2 | **PASS** |
| **Diagnostics Navigation Entry** | `test/ui/android/build_diagnostics_sheet_test.dart` | 1 | **PASS** |
| **Workspace Build Header** | `test/ui/workspace_android_build_test.dart` | 1 | **PASS** |
| **Core Domain Models** | `packages/nomad_core/test/**` | 20 | **PASS** |
| **Full Regression Suite** | `apps/nomad_mobile/test/**` | 316 | **PASS** |
| **Static Code Analysis** | `flutter analyze` | — | **0 Warnings / 0 Errors** |

---

## 5. Physical Hardware Verification Boundaries (Open Items)

While automated tests completely cover the platform channel contract, method payloads, error mappings, and UI state machines, Android system dialogs cannot be exercised in the headless VM. The following physical device checks remain open in the defect register:

- **`AL10-DEV-01` (SAF Export on Hardware):** Execute export on physical Android 13/14 device; verify destination file integrity in Downloads/external storage and handle user dismissal in the document picker.
- **`AL10-DEV-02` (Installer Intent & Permission Flow):** Verify navigation to Android OS "Install unknown apps" settings page when toggled off, and verify handoff to system PackageInstaller dialog when enabled.
- **`AL10-DEV-03` (Native Share Sheet):** Verify OS Chooser popup, MIME resolution (`application/vnd.android.package-archive`), and read-permission grant to recipient apps (e.g., Drive, Files, Nearby Share).

---

## 6. Sprint File Inventory

```
docs/phases/phase-AL/AL10/
├── AL10_BASELINE_AUDIT.md
├── AL10_IMPLEMENTATION_PLAN.md
├── AL10_ANDROID_ARTIFACT_INTEGRATION.md
├── AL10_DEFECT_REGISTER.md
├── AL10_TEST_REPORT.md
└── SPRINT_COMPLETION_REPORT.md

apps/nomad_mobile/
├── android/app/src/main/
│   ├── AndroidManifest.xml                        # REQUEST_INSTALL_PACKAGES & FileProvider
│   ├── res/xml/nomad_file_paths.xml               # Scoped FileProvider path mapping
│   └── kotlin/com/nomadlab/nomad_mobile/
│       └── MainActivity.kt                        # SAF, Install, Share, Permission methods
├── lib/
│   ├── android_build/
│   │   ├── artifact_delivery_service.dart         # MethodChannel service bridge
│   │   └── artifact_manager.dart                  # deleteArtifact with path validation
│   └── ui/
│       ├── android/
│       │   ├── build_history_sheet.dart           # History & management bottom sheet
│       │   └── build_diagnostics_sheet.dart       # Wired history entry icon
│       └── workspace_view.dart                    # Wired history entry icon
└── test/
    ├── android_build/
    │   ├── artifact_delivery_service_test.dart
    │   └── artifact_manager_test.dart
    └── ui/android/
        ├── build_history_sheet_test.dart
        └── build_diagnostics_sheet_test.dart

REPO_INDEX.md                                      # Living index synchronized
```