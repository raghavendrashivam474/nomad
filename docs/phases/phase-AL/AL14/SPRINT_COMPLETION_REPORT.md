# AL-14 Sprint Completion Report: Project Portability & Workspace Reliability

- **Sprint**: AL-14
- **Branch**: `feat/AL-14-portability-and-workspace-reliability`
- **Baseline**: v-AL-13.1 (`6ac18a2`)
- **Status**: SPRINT COMPLETE

---

## 1. Executive Summary

Sprint AL-14 delivered full end-to-end project portability (Workstream PZ) and hardened workspace UI/build environment reliability (Workstream WR) for Nomad Mobile, meeting all sprint objectives without adding unapproved dependencies, without regressions to existing pipelines (AL-11 auth, Codespaces, Local Windows server), and maintaining a clean static analysis and test suite.

---

## 2. Capability Delivery Overview

### 2.1 Workstream PZ (Project Portability) — COMPLETE
1. **ZIP Export**:
   - `ArchiveExporter` packages workspace tree and generates root `nomad-project.json` manifest (Type A).
   - Integration with Android SAF via `ACTION_CREATE_DOCUMENT` and native share sheet via `ACTION_SEND`.
2. **ZIP Import**:
   - `ArchiveImporter` supports Type A (Nomad) and Type B (generic Web with `index.html` / Android with Gradle + manifest).
   - Generates unique `EntityId`s for imported projects and files (never overwrites).
   - Atomic rollback if import fails midway (zero orphaned records/files).
3. **Security Gate**:
   - `UntrustedArchiveValidator` strictly enforces:
     - Zip Slip path traversal rejection (`../`).
     - Zip Bomb rejection (100:1 ratio, 150MB expanded ceiling).
     - Max 5,000 entries, max 25MB single file, max 16 directory depth.
     - Sensitive file warnings (`.env`, `*.keystore`, `*.jks`, `id_rsa`).
     - Zero automatic code execution.
4. **Pre-Import Preview**:
   - `ImportPreviewDialog` renders project name, inferred type, file count, uncompressed size, sensitive file warnings, and ambiguous archive type selector with full responsive layout constraints.

### 2.2 Workstream WR (Workspace Reliability) — COMPLETE
1. **Build Environment Immutability**:
   - `AndroidBuildController.startBuild()` captures `effectiveProvider` into `_activeBuildProviderType` at start.
   - Public getter `activeBuildProviderType` exposes the initiation-time environment.
   - Reset on normal and error return paths.
2. **Responsive Header & Action Consolidation**:
   - Responsive `AppBar` adapting down to ultra-compact widths (< 340px) without `RenderFlex` overflow.
   - Primary actions (`build_apk_button`, `add_folder_button`, `add_file_button`) permanently visible across all screen sizes.
   - Secondary build actions (`build_history_button`, `build_diagnostics_button`) consolidated into `workspace_overflow_menu` when screen width is constrained (< 480px).
3. **Environment Switcher Lock**:
   - `environment_quick_switch_chip` condensed (`Win` / `Cloud` / `W` / `C`) on compact screens.
   - Disabled (`onPressed: null`) with progress spinner and locked tooltip while build is active (`_buildController.isBusy`).
4. **Single-Layout Responsive Explorer**:
   - Single layout maintained across all environments; long filenames truncated with `maxLines: 1` + `TextOverflow.ellipsis`.

---

## 3. Sprint Metrics & Quality Gates

| Quality Gate | Requirement | Actual Result |
| :--- | :--- | :--- |
| `flutter analyze` | 0 errors / 0 warnings | 0 errors / 0 warnings |
| `flutter test` | 100% pass | 448 / 448 passed (0 failures) |
| Portability Tests | >= 20 tests | 22 tests passing |
| Workspace Reliability Tests | Responsive + Lock tests | 4 tests passing |
| Regression on Existing Suites | 0 regressions | 0 regressions across all 52+ UI / E2E suites |
| RLA & Defect Register Discipline | All defects logged and verified | 12 defects logged, resolved, and verified (DEF-AL14-001 through DEF-AL14-012) |

---

## 4. Commits Produced

| Commit | Type | Scope | Description |
| :--- | :--- | :--- | :--- |
| `2c7bcc4` | `feat` | AL-14-PZ | Portability archive engine, security validator and core tests |
| `4602d3b` | `feat` | AL-14-PZ | Android SAF share channels and ProjectArchiveService orchestration |
| `1db1c73` | `feat` | AL-14-PZ | Import preview dialog and projects workspace integration |
| `390f043` | `docs` | AL-14-PZ | Defect register and RLA archive through 008 |
| `[WR-1]` | `feat` | AL-14-WR | Workspace responsive header, environment quick switch lock, and build controller immutability |
| `[WR-2]` | `docs` | AL-14 | Defect register closeout (009-012), RLA archive, and sprint reports |

---

## 5. Next Steps
- Push feature branch `feat/AL-14-portability-and-workspace-reliability` to `origin`.
- Proceed to Phase AL closeout / subsequent sprint planning as prioritized.