# RLA LEDGER (Reason · Log · Applied Fixes)
## MS-AL14.1: Adaptive Workspace & Project Import Experience

> **Convention**: Every defect or regression identified during this sprint is recorded in `DEFECT_REGISTER.md` and detailed here using the **R-L-A** methodology:
> - **R (Reason)**: Root-cause diagnosis and failure mechanism.
> - **L (Log)**: Raw reproduction log, test failure output, stack trace, or screenshot evidence.
> - **A (Applied Fixes)**: Step-by-step attempted fixes, discarded iterations, and final working solution.

---

### Entry Index
- [RLA-001: Tablet Explorer Header RenderFlex Overflow (3px - 10px)](#rla-001)
- [RLA-002: workspace_status_bar.dart URI Import Failure](#rla-002)
- [RLA-003: app_shell.dart AST Parenthesis/Bracket Mismatch](#rla-003)
- [RLA-004: PowerShell InsertRange Type Mismatch Truncates _openDiagnosticsSheet](#rla-004)
- [RLA-005: workspace_status_bar_test.dart Invalid BuildResult Constructor Parameter](#rla-005)

---

<a id="rla-001"></a>
### RLA-001: Tablet Explorer Header RenderFlex Overflow (3px - 10px)
- **Status**: RESOLVED
- **Cross-Ref**: DEF-001 in `DEFECT_REGISTER.md`
- **Component**: `apps/nomad_mobile/lib/ui/workspace_view.dart`

#### R — Reason
`workspace_view.dart:610` checks `final screenWidth = MediaQuery.sizeOf(context).width;` and `final isCompact = screenWidth < 480;`. On a tablet (e.g. 1280px landscape), `screenWidth` is 1280px, making `isCompact == false`. However, `app_shell.dart:394` confines `WorkspaceView` inside a `SizedBox` with `_explorerWidth` (default 280px, min 180px). Because `isCompact` is false, all actions (Environment chip "Local Win", Build APK, Build History, Build Diagnostics, New Folder, New File, Overflow) are packed into 280px width, exceeding available space by 3px (Cloud) to 10px (Local Windows).

#### L — Log
```text
A RenderFlex overflowed by 10.2 pixels on the right.
The relevant error-causing widget was:
  Row
  .../lib/ui/workspace_view.dart:679
The overflowing RenderFlex has an orientation of Axis.horizontal.
The edge of the RenderFlex that is overflowing has been marked in the rendering with a yellow and black striped pattern.

```

#### A — Applied Fixes (Plan)

* **Attempted / Planned:**
* Separate build/environment actions out of `WorkspaceView`'s `AppBar` into a dedicated `WorkspaceStatusBar` at the bottom of the tablet workspace.
* Replace global `MediaQuery.sizeOf(context).width` with pane-local `LayoutBuilder` inside `WorkspaceView` so even if resized to 180px, explorer controls adapt without overflow.
* Keep phone layout (`!isTablet`) intact with current single-`AppBar` layout.


* **Final Working Fix:** Wrapped `WorkspaceView` in pane-local `LayoutBuilder` so compact thresholds compute against pane width; introduced `isEmbeddedInSplitView: true` to suppress duplicate build actions in the explorer header when mounted alongside `WorkspaceStatusBar`.

---

### RLA-002: workspace_status_bar.dart URI Import Failure

* **Status**: RESOLVED
* **Cross-Ref**: DEF-002 in `DEFECT_REGISTER.md`
* **Component**: `apps/nomad_mobile/lib/ui/workspace_status_bar.dart`

#### R — Reason

`workspace_status_bar.dart` assumed relative imports `../android_build/build_environment_state.dart` and `../android_build/build_provider.dart`. Those files reside in different directories or packages (e.g. `nomad_core` or `lib/data/` or `lib/android_build/providers/`).

#### L — Log

```text
error - Target of URI doesn't exist: '../android_build/build_environment_state.dart' - lib\ui\workspace_status_bar.dart:5:8
error - Target of URI doesn't exist: '../android_build/build_provider.dart' - lib\ui\workspace_status_bar.dart:6:8
error - Undefined class 'BuildEnvironmentState' - lib\ui\workspace_status_bar.dart:18:9
error - Undefined name 'BuildProviderType' - lib\ui\workspace_status_bar.dart:59:65

```

#### A — Applied Fixes (Plan)

* **Attempted / Planned:** Locate actual definitions of `BuildEnvironmentState` and `BuildProviderType` across the repo and update imports in `workspace_status_bar.dart`.
* **Final Working Fix:** Corrected imports to `../android_build/providers/` and updated cloud provider enum to `BuildProviderType.remoteRunner`.

---

### RLA-003: app_shell.dart AST Parenthesis/Bracket Mismatch

* **Status**: RESOLVED
* **Cross-Ref**: DEF-003 in `DEFECT_REGISTER.md`
* **Component**: `apps/nomad_mobile/lib/app/app_shell.dart`

#### R — Reason

Wrapping the tablet split-pane `Row` inside a `Column` with `Expanded` in `app_shell.dart` altered the nesting depth of the ternary expression `_selectedIndex == 0 ? TerminalView(...) : ....` The closure replacement around line 636 mismatched the surrounding `Scaffold` / `body` widget tree brackets.

#### L — Log

```text
lib/app/app_shell.dart:394:45: Error: Can't find ')' to match '('.
                                    Expanded(
                                            ^
lib/app/app_shell.dart:659:34: Error: Expected ':' before this.
                                ),
                                 ^

```

#### A — Applied Fixes (Plan)

* **Attempted / Planned:** Inspect the exact lines in `app_shell.dart` around lines 385–400 and 630–660, revert `app_shell.dart`, and construct an exact, balanced widget structure.
* **Final Working Fix:** Replaced line-index heuristics with exact block substitution wrapping the tablet split-pane `Row` in `Column([ Expanded(child: Row(...)), WorkspaceStatusBar(...) ])`, preserving ternary and AST bracket balances.

---

### RLA-004: PowerShell InsertRange Type Mismatch Truncates _openDiagnosticsSheet

* **Status**: RESOLVED
* **Cross-Ref**: DEF-004 in `DEFECT_REGISTER.md`
* **Component**: `apps/nomad_mobile/lib/ui/workspace_status_bar.dart`

#### R — Reason

A PowerShell list manipulation script called `$lines.InsertRange(98, $replacement)` where `$replacement` was an untyped array (`System.Object[]`). The .NET `List[string].InsertRange` method requires `IEnumerable[string]`, throwing a runtime type mismatch exception after `RemoveRange` had already deleted the method body. Saving the file left `_openDiagnosticsSheet` empty, causing an analyzer warning for unused import `build_diagnostics_sheet.dart`.

#### L — Log

```text
Cannot convert argument "collection", with value: "System.Object[]", for "InsertRange" to type "System.Collections.Generic.IEnumerable`1[System.String]"
warning - Unused import: 'android/build_diagnostics_sheet.dart'. Try removing the import directive - lib\ui\workspace_status_bar.dart:7:8 - unused_import
```

#### A — Applied Fixes

* **Attempted / Planned:** Discard line-index list manipulation in favor of strict single-occurrence exact string substitution (`Replace-Once`) with validation preconditions.
* **Final Working Fix:** Restored `_openDiagnosticsSheet` using `Replace-Once`, added optional `onOpenDiagnostics` callback, and passed full `projectId` and `projectName` fallbacks.

---

### RLA-005: workspace_status_bar_test.dart Invalid BuildResult Constructor Parameter

* **Status**: RESOLVED
* **Cross-Ref**: DEF-005 in `DEFECT_REGISTER.md`
* **Component**: `apps/nomad_mobile/test/ui/workspace_status_bar_test.dart`

#### R — Reason

`BuildResult` is an immutable model defined in `lib/android_build/build_result.dart` taking required `status: BuildStatus`, `log: String`, `duration: Duration`, and optional `errorMessage: String?`. The getter `isSuccess` is computed from `status == BuildStatus.success`. The test attempted to pass `isSuccess: false` as a named constructor parameter, causing a Dart compiler failure during test compilation.

#### L — Log

```text
test/ui/workspace_status_bar_test.dart:169:9: Error: No named parameter with the name 'isSuccess'.
        isSuccess: false,
        ^^^^^^^^^
lib/android_build/build_result.dart:22:9: Context: Found this candidate, but the arguments don't match.
  const BuildResult({
```

#### A — Applied Fixes

* **Attempted / Planned:** Inspect `lib/android_build/build_result.dart` for constructor signature.
* **Final Working Fix:** Updated test to construct `const BuildResult(status: BuildStatus.failure, log: "...", duration: Duration(seconds: 4), errorMessage: "...")`. Verified all 5 status bar widget tests pass.nn---

### RLA-007: projects_view_import_test.dart Incorrect Dialog Confirm Button Key

* **Status**: RESOLVED
* **Cross-Ref**: DEF-007 in `DEFECT_REGISTER.md`
* **Component**: `apps/nomad_mobile/test/ui/projects_view_import_test.dart`

#### R — Reason

`import_preview_dialog.dart` assigns `key: const Key('import_dialog_confirm_button')` to the confirmation dialog action. The test widget finder looked for `confirm_import_button`, causing finder mismatch.

#### L — Log

```text
Expected: exactly one matching candidate
  Actual: _KeyWidgetFinder:<Found 0 widgets with key [<'confirm_import_button'>]: []>
```

#### A — Applied Fixes

Final Working Fix: Replaced confirm_import_button with import_dialog_confirm_button in test/ui/projects_view_import_test.dart.
