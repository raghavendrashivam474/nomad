# AL-14 Implementation Report: Project Portability & Workspace Reliability

- **Sprint**: AL-14
- **Branch**: `feat/AL-14-portability-and-workspace-reliability`
- **Baseline**: v-AL-13.1 (`6ac18a2`)
- **Status**: COMPLETE (PZ) + COMPLETE (WR)

---

## 1. Workstream PZ: Project Portability (Committed: 2c7bcc4, 4602d3b, 1db1c73, 390f043)

### 1.1 Archive Engine (`lib/portability/`)
- `ArchiveExporter`: Serializes Nomad projects to ZIP archives with root `nomad-project.json` manifest (Type A).
- `ArchiveImporter`: Imports Type A (Nomad) and Type B (generic Web with `index.html` / Android with Gradle + manifest) archives; always generates a new `EntityId` (never overwrites existing projects).
- `UntrustedArchiveValidator`: Security gate for untrusted archives:
  - Zip Slip path traversal rejection.
  - Zip Bomb rejection (100:1 compression ratio cap, 150MB expanded cap).
  - Max 5,000 entries, max 25MB single file, max 16 directory depth.
  - Sensitive file detection (`.env`, `*.keystore`, `*.jks`, `id_rsa`).
  - Zero code execution of imported content.

### 1.2 Android Platform Channels
- SAF save via `ACTION_CREATE_DOCUMENT` and native share sheet via `ACTION_SEND` (reused existing platform channel infrastructure; no new dependencies).

### 1.3 Orchestration (`ProjectArchiveService`)
- Export / import / preview orchestration with atomic rollback on failure (no orphaned records or files).

### 1.4 UI Integration
- `ImportPreviewDialog`: pre-import preview (project name, inferred type, file count, uncompressed size, sensitive file warnings, target type selection for ambiguous archives).
- `WorkspaceView` overflow menu entries: Export as ZIP, Share Archive.
- Projects screen import flow.

---

## 2. Workstream WR: Workspace Reliability

### 2.1 Build Environment Immutability (`lib/android_build/android_build_controller.dart`)
- `startBuild()` snapshots `effectiveProvider` into `_activeBuildProviderType` at initiation time.
- Public `activeBuildProviderType` getter exposes the initiation-time provider.
- Snapshot cleared on both normal return and `catch` fallback return paths.
- Effect: The build environment used by an active build cannot be mutated mid-build by environment switching.

### 2.2 Responsive Workspace Header (`lib/ui/workspace_view.dart`)
- Adaptive `AppBar` using `MediaQuery.sizeOf(context).width`:
  - Wide (>= 480px logical): full chip label (`Local Win` / `Cloud`), all actions inline.
  - Compact (< 480px): condensed chip label (`Win` / `Cloud`); secondary Android build actions (`build_history_button`, `build_diagnostics_button`) fold into `workspace_overflow_menu`.
  - Ultra-compact (< 340px): chip reduces to `W` / `C`.
- Primary actions always present in header across all widths: `build_apk_button`, `add_folder_button`, `add_file_button`.
- Environment quick-switch chip (`environment_quick_switch_chip`):
  - Disabled (`onPressed: null`) while `_buildController.isBusy` with tooltip `Build in progress (environment locked)` and disabled icon/label colors.
  - Re-merges `environmentState` and `_buildController` listenables so the chip rebuilds on build state changes.
- Project title / breadcrumb: single-line `TextOverflow.ellipsis` (retained).

### 2.3 Explorer Truncation
- File/folder `ListTile` titles already render with `maxLines: 1` + `TextOverflow.ellipsis` (verified in baseline; no separate environment layouts required anywhere).

---

## 3. Test Coverage Added This Sprint
- `test/portability/*`: 22 portability tests (export, import, security validator, service orchestration).
- `test/ui/workspace_responsive_header_test.dart`: 4 widget tests:
  1. Wide screen (800px) renders all actions inline.
  2. Compact screen (360px) condenses chip and folds secondary actions, zero overflow exceptions.
  3. Ultra-compact (280px) reduces chip label, zero overflow exceptions.
  4. Environment chip locks while build busy, unlocks after.

---

## 4. Preserved Capabilities (No Regressions)
- AL-11 authentication, Codespaces pipeline, Local Windows server.
- `BuildEnvironmentState`, `BuildOrchestrator`, 5 starter templates, app identity.
- All 52 pre-sprint UI regression tests and full E2E suites remain green.