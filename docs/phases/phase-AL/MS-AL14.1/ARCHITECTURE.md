# ARCHITECTURE SPECIFICATION
## MS-AL14.1: Adaptive Workspace & Project Import Architecture

### 1. Architectural Component Map
- `apps/nomad_mobile/lib/app/app_shell.dart`:
  - Primary responsive orchestrator.
  - Determines `isTablet` via `constraints.maxWidth >= kTabletBreakpoint`.
  - In tablet mode, coordinates `NavigationRail`, resizable `WorkspaceView` (left), `_ResizableDivider`, Editor tabs / `EditorView` (right), and `WorkspaceStatusBar` (bottom).
- `apps/nomad_mobile/lib/ui/workspace_view.dart`:
  - Adaptive file explorer.
  - Sizing decisions governed by pane-local `LayoutBuilder` constraints.
  - In tablet mode, delegates build/environment controls to `WorkspaceStatusBar` to eliminate explorer header congestion.
- `apps/nomad_mobile/lib/ui/workspace_status_bar.dart`:
  - Reusable bottom status bar component for tablet workspace.
  - Manages `EnvironmentQuickSwitch` and `AndroidBuildController` actions.
  - Preserves AL-14 environment lock during active builds.
- `apps/nomad_mobile/lib/ui/projects_view.dart`:
  - Exposes Import ZIP action.
  - Orchestrates staged inspection, preview, progress, error mapping, and completion dialog.
- `apps/nomad_mobile/lib/ui/portability/import_progress_dialog.dart`:
  - Clean progress modal displaying actual import stages.
- `apps/nomad_mobile/lib/ui/portability/import_completion_dialog.dart`:
  - Implements C5 locked decision: explicit offer to open imported project or remain in Projects.

### 2. State & Ownership Invariants
1. `EnvironmentState` remains the single source of truth for active build provider (`cloud` vs `localServer`).
2. `AndroidBuildController` snapshotting behavior at build initiation is strictly preserved.
3. `ProjectArchiveService` handles all SAF file staging and cleanup. No duplicate archive extraction routines are introduced.
4. `ProjectRepository` and `WorkspaceRepository` remain canonical persistence layers.
