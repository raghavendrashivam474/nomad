# WORKSPACE LAYOUT SPECIFICATION
## MS-AL14.1: Adaptive Workspace Layout

### 1. Overview
This specification governs how Nomad's workspace adapts across phone, tablet portrait, tablet landscape, and split-screen multi-window modes without clipping, overflow, or loss of functionality.

### 2. Functional Layout Regions
Nomad workspace operates in two distinct modes depending on allocated pane constraints:

#### 2.1 Mode 1: Phone / Standalone Compact (< 600px width)
- Rendered via `WorkspaceView` inside `app_shell.dart`.
- Uses a unified top `AppBar`:
  - **Leading**: Optional back arrow to Projects.
  - **Title**: Project name or folder breadcrumbs (single line, ellipsis overflow).
  - **Actions**:
    - Environment quick-switch chip (compact label 'Cloud' / 'Win', locked when build is busy).
    - Build APK icon or busy spinner.
    - New Folder icon button.
    - New File icon button.
    - Overflow popup menu (`Icons.more_vert`) containing:
      - Build History (when compact).
      - Build Diagnostics (when compact and lastResult is present).
      - Export as ZIP.
      - Share Archive.
- **Body**: File/folder explorer list with folder drill-down and 'Go up' navigation.
- **Bottom**: No bottom status bar is displayed on phones to maximize vertical code editing area.

#### 2.2 Mode 2: Tablet / Split-Pane Workspace (>= 600px display width)
- Structured across three functional regions:
  1. **Top Navigation Header** (`WorkspaceView` AppBar):
     - Back button (when standalone) or Project Identity.
     - Breadcrumbs showing active folder hierarchy.
     - New Folder button (`Key('add_folder_button')`).
     - New File button (`Key('add_file_button')`).
     - Overflow menu (`Key('workspace_overflow_menu')`) with Export ZIP and Share Archive.
  2. **Main Workspace**:
     - **Left**: Explorer pane (resizable, width clamped between 180px and allocated max fraction).
     - **Divider**: `_ResizableDivider` with drag handling.
     - **Right**: Tab bar (`_openTabs`) and active editor (`EditorView`) or web preview.
  3. **Bottom Workspace Status Bar** (`WorkspaceStatusBar`):
     - Placed at the bottom of the tablet workspace.
     - Contains:
       - Environment selector chip (`Key('environment_quick_switch_chip')`).
       - Build action trigger / spinner (`Key('build_apk_button')`).
       - Build History button (`Key('build_history_button')`).
       - Build Diagnostics button (`Key('build_diagnostics_button')`).

### 3. Constraint-Aware Sizing Rules
1. Never determine explorer pane action layout from `MediaQuery.sizeOf(context).width`.
2. Wrap `WorkspaceView` top header and explorer in `LayoutBuilder`.
3. Breakpoints for the explorer pane:
   - `paneWidth < 240`: Ultra-compact (icon-only or truncated breadcrumbs).
   - `paneWidth < 380`: Compact (essential actions + overflow).
   - `paneWidth >= 380`: Standard.
4. When `WorkspaceView` is rendered with `isTablet == true` (embedded alongside editor), build/environment controls are omitted from the explorer AppBar because they reside in `WorkspaceStatusBar`.
