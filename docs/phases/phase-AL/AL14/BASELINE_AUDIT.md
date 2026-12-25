# AL-14 · Baseline Audit Report

- **Sprint**: AL-14 (Project Portability & Workspace Reliability)
- **Baseline Commit**: `6ac18a2` (`v-AL-13.1`)
- **Status**: PASSED / APPROVED FOR IMPLEMENTATION

---

## 1. Project Domain & Persistence Layer
- **Domain Entities**:
  - `Project` (`packages/nomad_core/lib/src/domain/project.dart`): Immutable, identified by `EntityId`, carries `ProjectType` (`web` or `android`).
  - `FileNode` (`packages/nomad_core/lib/src/domain/file_node.dart`): Represents a file or folder in a project's tree. Uses `parentId` to form the hierarchy.
- **Repositories**:
  - `ProjectRepository` & `LocalProjectRepository`: Backed by SQLite table `projects`.
  - `WorkspaceRepository` & `LocalWorkspaceRepository`: Backed by SQLite table `file_nodes`.
  - `FileContentRepository` & `LocalFileContentRepository`: File contents stored as `<fileNodeId>.txt` in `getApplicationDocumentsDirectory()/nomad_workspaces/<projectId>/`.
- **Existing Creation & Rollback Patterns**:
  - `ProjectsView._createProject()` creates the project, folder tree, and initial files within a single try-catch block. On failure, it invokes `repository.deleteProject(projectId)` to cleanly roll back SQLite and filesystem state.

---

## 2. Storage Access Framework (SAF) & Platform Channel
- `MainActivity.kt` and `AndroidArtifactDeliveryService` currently provide:
  - `exportArtifact`: Uses `Intent.ACTION_CREATE_DOCUMENT` to write files to user-chosen storage.
  - `shareArtifact`: Uses `Intent.ACTION_SEND` with `FileProvider` content URIs.
- **Extension Strategy**: We will extend the existing MethodChannel or add dedicated SAF document-opening capabilities (`ACTION_OPEN_DOCUMENT`) so ZIP archives can be picked and saved securely through Android's native SAF without requiring heavy third-party plugins.

---

## 3. Dependency Tree Audit
- **Existing Dependencies**: `sqflite`, `path`, `path_provider`, `uuid`, `crypto`, `flutter_secure_storage`, `webview_flutter`.
- **Identified Gap**: No ZIP decompression/compression library is present.
- **Proposed Addition**: `archive: ^3.6.1` (pure Dart, zero native C dependencies, platform-agnostic, works on Android, iOS, Web, and Desktop).

---

## 4. Workspace Layout Audit
- `AppShell` splits tablet view into:
  - `NavigationRail` (fixed width)
  - `WorkspaceView` (Explorer pane, constrained to `kMinExplorerWidth` = 180.0px up to 50% screen width)
  - Resizable divider
  - `EditorView` (Editor pane, min width 240.0px)
- `WorkspaceView` contains an `AppBar` with multiple action icons and an `ActionChip` for environment switching. In narrow widths (180–280px), the actions overflow horizontally.