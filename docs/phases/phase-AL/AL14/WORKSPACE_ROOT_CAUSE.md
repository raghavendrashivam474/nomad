# AL-14 · Workspace Reliability Root Cause Analysis

---

## 1. Problem Description
In Cloud build environment (Codespaces), switching to or opening an Android project in Tablet mode exhibits horizontal layout overflow (`A RenderFlex overflowed by ... pixels on the right`) inside the workspace explorer `AppBar`.

---

## 2. Root Cause Breakdown
1. **Fixed-Width Explorer Pane in Tablet Layout**:
   - In `AppShell.dart`, the explorer pane is sized via:
     ```dart
     SizedBox(
       width: _explorerWidth.clamp(kMinExplorerWidth, ...),
       child: WorkspaceView(...)
     )
     ```
   - `kMinExplorerWidth` is **180.0px** and default is **280.0px**.
2. **AppBar Action Overcrowding in `WorkspaceView.dart`**:
   - `WorkspaceView.dart` renders an `AppBar` with:
     - Project title / breadcrumbs (`Text` with ellipsis)
     - `ActionChip` for Active Environment ('Local Win' or 'Cloud')
     - `Row` containing Build APK, Build History, and Build Diagnostics (dynamic) buttons
     - New Folder button
     - New File button
   - Total minimum width required for these actions alone exceeds **240px**. When the title is included, any explorer width below ~320px results in an immediate horizontal overflow.
3. **Why Local Windows Appeared Fixed While Cloud Overflowed**:
   - The Local Windows fix previously condensed the chip padding, but when dynamic diagnostics icons or Cloud labels appear, or when the user drags the explorer pane narrower than 300px, the `AppBar.actions` list overflows unconditionally regardless of provider.

---

## 3. Resolution Plan
1. **Responsive Workspace Header**:
   - In `WorkspaceView.dart`, group secondary actions (Build History, Diagnostics, Environment Switcher) into an overflow / more menu or a responsive compact toolbar when width is constrained.
   - Ensure the Environment Quick-Switch Chip and Build Button remain accessible without expanding beyond the pane width.
2. **Explorer Filename Wrapping & Truncation**:
   - Apply `TextOverflow.ellipsis` and `maxLines: 1` with `Flexible` / `Expanded` across all explorer list tiles and dialogs.
3. **Unified Responsive Behavior**:
   - Maintain a single shared layout for both Local Windows and Cloud environments.