# BASELINE AUDIT & IMPLEMENTATION SPECIFICATION
## MS-AL14.1: Adaptive Workspace & Project Import Experience
**Nomad · Phase AL · Micro-Sprint MS-AL14.1**  
**Authoritative Baseline:** `v-AL-14` (commit `6445c94c66b9e06dcdf786099dff3c5508eeee92`)  
**Gate:** AL14.1-0  
**Status:** PENDING REVIEW

---

### 1. Executive Summary & Baseline Validation
The baseline `v-AL-14` was checked out cleanly on branch `feat/MS-AL14.1-adaptive-workspace-import`.
- `flutter analyze` across `apps/nomad_mobile`: **0 issues**.
- Existing test suite (`test/portability/`, `test/ui/workspace_responsive_header_test.dart`, `test/ui/workspace_resizable_panels_test.dart`): **27 passed**.
- No new third-party dependencies are required; `archive: ^3.6.1`, `sqflite`, and `path_provider` are already present in `pubspec.yaml`.

---

### 2. Workstream A: Adaptive Workspace Audit & Root Cause Analysis

#### 2.1 Current Hierarchy & Root Cause
In `apps/nomad_mobile/lib/app/app_shell.dart` (lines 387–424):
- When `isTablet` (`constraints.maxWidth >= kTabletBreakpoint` = 600.0), `WorkspaceView` is rendered as the left column inside a `SizedBox`:

```dart
SizedBox(
  width: _explorerWidth.clamp(
    kMinExplorerWidth, // 180.0
    (constraints.maxWidth * kMaxExplorerFraction)
        .clamp(kMinExplorerWidth, constraints.maxWidth - kMinEditorWidth),
  ),
  child: WorkspaceView(...),
)

```

In `apps/nomad_mobile/lib/ui/workspace_view.dart` (lines 610–612):

```dart
final screenWidth = MediaQuery.sizeOf(context).width;
final isCompact = screenWidth < 480;
final isUltraCompact = screenWidth < 340;

```

**Defect Mechanism:**

On a tablet in landscape (e.g., 1280x800), `MediaQuery.sizeOf(context).width` evaluates to `1280.0`. Thus, `isCompact` and `isUltraCompact` are both `false`, even though the enclosing `SizedBox` allocates only `_explorerWidth` (default `280.0` px) to `WorkspaceView`.

Because `isCompact == false`, `WorkspaceView` renders into its 280px `AppBar`:

1. Full environment label `"Local Win"` (or `"Cloud"`) via `ActionChip`.
2. Build APK button or in-progress indicator.
3. Direct `IconButton` for Build History.
4. Direct `IconButton` for Build Diagnostics (when last result is present).
5. Direct `IconButton` for New Folder.
6. Direct `IconButton` for New File.
7. `PopupMenuButton` for More Options.
8. Back button and project/folder breadcrumb `Text`.

Total width needed for these action widgets exceeds 290px, causing a 3px to 10px `RenderFlex` overflow and pushing the overflow menu icon out of bounds.

#### 2.2 Preserving Mobile Experience

On phones (`!isTablet`), `WorkspaceView` is rendered full-screen in `app_shell.dart:360` with its own `Scaffold` and `AppBar`. The existing responsive chip label and popup overflow menu layout are proven to work cleanly on mobile displays (tested down to 280px). Mobile layout must remain visually and functionally equivalent to AL-14.

#### 2.3 Approved Target Tablet Architecture

On tablets:

* **Top Header:** Breadcrumbs, Project Name, New File, New Folder, More Options.
* **Main Workspace:** Resizable split pane between Explorer and Editor.
* **Bottom Workspace Status Bar (`WorkspaceStatusBar`):**
* Environment quick-switch chip (locked during active builds).
* Build APK trigger and progress indicator.
* Build History button.
* Build Diagnostics button.


* **Constraint-Aware Breakpoints:**
Replace `MediaQuery.sizeOf(context).width` checks with pane-local `LayoutBuilder` / `BoxConstraints` inside `WorkspaceView`, decoupling explorer decisions from global display size.

---

### 3. Workstreams B & C: Project Import Audit

#### 3.1 Existing Capabilities Reused

The AL-14 import engine is complete and tested:

* **`ArchiveImporter`** (`apps/nomad_mobile/lib/portability/archive_importer.dart`):
Inspection, safety checks, project-type detection (Nomad, Web, Android), extraction, directory traversal validation, and rollback.
* **`ArchiveSecurityValidator`** (`apps/nomad_mobile/lib/portability/archive_security_validator.dart`):
Enforces 100:1 compression ratio, 150 MB max expanded size, 5,000 entries max, 25 MB max file, 16 max depth, Zip Slip path traversal rejection.
* **`ProjectArchiveService`** (`apps/nomad_mobile/lib/portability/project_archive_service.dart`):
Bridges SAF file picker (`pickZipArchive`), staging to temporary cache, and calling `ArchiveImporter`.
* **`ImportPreviewDialog`** (`apps/nomad_mobile/lib/ui/portability/import_preview_dialog.dart`):
Displays project name, type, file count, archive size, and security warnings.

#### 3.2 Gaps Identified in Existing `projects_view.dart`

* **Discoverability:** `projects_view.dart` contains an `IconButton(icon: Icon(Icons.file_download_outlined))` in the `AppBar`, but lacks prominent presentation alongside `"Create New Project"` on both phone and tablet.
* **Progress Feedback:** Execution of `_archiveService.executeImport` happens silently in the background with only a simple `SnackBar` on completion.
* **Cancellation & Duplicate Guard:** No loading/progress overlay is shown; repeated taps can trigger duplicate file-picker operations or import invocations.
* **Error Handling:** Exceptions catch as `e.toString()` without user-friendly translation of domain limits.
* **C5 Locked Requirement (Explicit Open Project Offer):**
AL-14 merely showed: `Imported "$name" successfully.`
Requirement C5 mandates an explicit dialog/prompt after successful import:
* Header: `"Project imported successfully"`
* Subtitle: `"Your project is ready in Nomad."`
* Project badge: Name, project type, `"Imported"` tag.
* Action button: `"Open Project"`.
* Dismiss/Cancel action: keeps user on the Projects screen.
* Projects list refreshes immediately.



---

### 4. Minimal Implementation Plan

#### Workstream A (Adaptive Workspace)

* In `apps/nomad_mobile/lib/ui/workspace_view.dart`:
* Wrap the explorer header/content in `LayoutBuilder`.
* Calculate `isCompact` and `isUltraCompact` from `constraints.maxWidth` instead of global `MediaQuery`.
* Support a dedicated `isEmbeddedInSplitView` / `isTablet` mode where build/environment controls are offloaded to `WorkspaceStatusBar`.


* In `apps/nomad_mobile/lib/ui/workspace_status_bar.dart` (new component):
* Implement bottom status bar (Environment chip, Build action, progress indicator, Diagnostics, History).
* Wire to existing `EnvironmentState` and `AndroidBuildController`.
* Adhere to active-build environment lock.


* In `apps/nomad_mobile/lib/app/app_shell.dart`:
* Render `WorkspaceStatusBar` across the bottom in tablet mode.



#### Workstream B & C (Projects Import & UX Polish)

* In `apps/nomad_mobile/lib/ui/projects_view.dart`:
* Enhance the `"Import ZIP"` action in the Projects `AppBar` and empty state with clear labeling and styling.
* Implement an import progress dialog/modal (`ImportProgressDialog`) displaying stages:
* Inspecting archive…
* Checking archive safety…
* Extracting project files…
* Creating Nomad project…
* Finalizing import…


* Add duplicate submission prevention (`_isImporting` state lock).
* Implement safe cancellation and staging cleanup via `_archiveService.discardStagedArchive()`.
* User-friendly error mapping for domain exceptions.
* Implement the locked C5 Completion Dialog offering explicit `"Open Project"` selection.



---

### 5. Architectural Invariants Maintained

* Zero new package dependencies.
* No database migrations or schema alterations.
* Reuses existing `ProjectArchiveService` and `ArchiveImporter` without duplication.
* Build snapshot behavior and `AndroidBuildController` locks preserved.
* No changes to Codespaces, ADB, or Local Windows Build server routing.