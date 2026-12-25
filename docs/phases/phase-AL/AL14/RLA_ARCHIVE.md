# AL-14 · RLA Archive (Reason · Log · Apply)

- **Sprint**: AL-14 (Project Portability & Workspace Reliability)
- **Baseline**: v-AL-13.1 (`6ac18a2`)
- **Status**: ACTIVE CHRONOLOGICAL LOG

The RLA Archive documents every incident encountered during the sprint using the three-stage discipline:
1. **Reason**: Root cause, mechanism of failure, and trigger.
2. **Log**: Observations, diagnostic traces, and attempted fixes.
3. **Apply**: The surgical resolution applied, permanent mitigations, and verification.

---

## Incident RLA-001: PowerShell String Expansion in Dart Source Generation

### 1. Reason
When generating Dart files through PowerShell scripts using double-quoted here-strings (`@" ... "@`), PowerShell interprets:
- `$variable` and `${...}` as PowerShell environment variable expansions (expanding Dart string interpolations to empty strings).
- Backticks (`` ` ``) as PowerShell escape sequences (e.g. `` `n `` evaluated as ASCII `\n`, stripping `` `nomad-project.json` `` down to `omad-project.json`).

### 2. Log
- **Discovered**: AL14-PZ1 while running `archive_importer_test.dart`.
- **Compiler Trace**:
  - `Error: String starting with ' must end with ' at final key = '\/\';`
  - `Error: Variables must be declared using keywords... omad-project.json`
  - `Error: Member not found: 'ArchiveSecurityValidator.sanitizeEntryPath'`
- **Attempts**: Verified that using single-quoted here-strings (`@' ... '@`) instructs PowerShell to treat the enclosed payload as 100% verbatim raw text without interpolation.

### 3. Apply
- Re-emitted all portability Dart files using single-quoted here-strings (`@' ... '@`).
- Fixed null-safety fallback in `NomadProjectMetadata`.
- **Verification**: Ran `flutter test test/portability/archive_importer_test.dart` -> 7/7 tests passed cleanly.

---

## Incident RLA-002: Signature Mismatch in ProjectArchiveService Orchestrator

### 1. Reason
`ProjectArchiveService` attempted to invoke `ArchiveImporter.inspectArchive`, `ArchiveImporter.importArchive`, and `ArchiveExporter.exportProject` as static utility methods with different parameter names (`originalFileName` vs `fallbackName`, `importArchive` vs `importProject`). Furthermore, `ArchiveExporter.exportProject` returns an `ExportSnapshotResult` model holding `zipBytes: List<int>` rather than raw byte arrays directly.

### 2. Log
- **Discovered**: AL14-PZ3 during `flutter analyze lib/portability/project_archive_service.dart`.
- **Analyzer Trace**:
  - `error - Instance member 'inspectArchive' can't be accessed using static access`
  - `error - The named parameter 'originalFileName' isn't defined`
  - `error - The method 'importArchive' isn't defined for the type 'ArchiveImporter'`
  - `error - The argument type 'ExportSnapshotResult' can't be assigned to the parameter type 'List<int>'`

### 3. Apply
- Instantiate `ArchiveImporter` and `ArchiveExporter` with the provided repository dependencies in `ProjectArchiveService`.
- Correct method calls to `importer.inspectArchive(bytes, fallbackName: fileName)` and `importer.importProject(...)`.
- Access `.zipBytes` from `ExportSnapshotResult` and write to temporary export storage.
- **Verification**: `flutter analyze lib/portability/project_archive_service.dart` produces zero issues.

---

## Incident RLA-003: Property & Token Mismatch in ImportPreviewDialog

### 1. Reason
`ImportPreviewDialog` referenced properties that did not match the `ArchiveInspectionResult` model definition:
- Referenced `inspection.uncompressedBytes` instead of `inspection.formattedSize` / `inspection.uncompressedByteSize`.
- Referenced `inspection.sensitiveWarnings` instead of `inspection.warnings`.
- Referenced undefined tokens `NomadBrand.space6` and `NomadBrand.space2`.

### 2. Log
- **Discovered**: AL14-PZ4 during `flutter analyze lib/ui/portability/import_preview_dialog.dart`.
- **Analyzer Trace**:
  - `error - The getter 'uncompressedBytes' isn't defined for the type 'ArchiveInspectionResult'`
  - `error - The getter 'sensitiveWarnings' isn't defined for the type 'ArchiveInspectionResult'`
  - `error - The getter 'space6' isn't defined for the type 'NomadBrand'`
  - `error - The getter 'space2' isn't defined for the type 'NomadBrand'`

### 3. Apply
- Corrected getter access to `inspection.formattedSize` and `inspection.warnings`.
- Replaced undefined spacing tokens with valid `NomadBrand.space4`.
- Added `// ignore: deprecated_member_use` for `DropdownButtonFormField.value` matching codebase pattern.
- **Verification**: `flutter analyze lib/ui/portability/import_preview_dialog.dart` produces zero issues.

---

## Incident RLA-004: WorkspaceView Compilation Error on Baseline Move/Delete Methods
### 1. Reason
During the integration of project export and share actions into `WorkspaceView`, manual editing of the file without prior inspection of baseline lines 420-560 inadvertently replaced baseline move and delete dialog logic with calls to a non-existent `WorkspaceRepository.deleteFolderRecursive` method and reintroduced deprecated `RadioListTile.onChanged` parameter usages.

### 2. Log
- **Discovered**: AL14-PZ5 during `flutter analyze lib/ui/workspace_view.dart`.
- **Analyzer Trace**:
  - `error - The method 'deleteFolderRecursive' isn't defined for the type 'WorkspaceRepository'`
  - `info - 'onChanged' is deprecated and shouldn't be used` (on `RadioListTile`)

### 3. Apply
- Restored the verbatim baseline move and delete dialog implementations from commit `6ac18a2`.
- Preserved the new Export/Share actions, overflow menu (`workspace_overflow_menu`), `ProjectArchiveService` wiring, and single-line ellipsis truncation on breadcrumbs and explorer nodes.
- **Verification**: `flutter analyze lib/ui/workspace_view.dart` produced zero issues, and `flutter test test/ui/workspace_view_test.dart` passed cleanly (52/52 tests).

---

## Incident RLA-005: Horizontal Layout Overflow in ImportPreviewDialog
### 1. Reason
During widget test execution of `ImportPreviewDialog` (`test/portability/import_preview_dialog_test.dart`), Flutter's rendering library threw two `RenderFlex` overflow assertions:
1. `_buildSummaryRow` overflowed by 102 pixels horizontally on the right due to an unconstrained `Text(label)` and `Text(value)` separated by `Spacer()` inside a bounded 380px dialog container.
2. The sensitive files warning banner header overflowed by 10 pixels horizontally due to an unconstrained `Text('Sensitive Files Detected')` placed in a `Row` alongside an icon and fixed spacing.

### 2. Log
- **Discovered**: AL14-PZ6 during `flutter test test/portability/import_preview_dialog_test.dart`.
- **Render Trace**:
  - `A RenderFlex overflowed by 102 pixels on the right.` at `lib/ui/portability/import_preview_dialog.dart:346`
  - `A RenderFlex overflowed by 10 pixels on the right.` at `lib/ui/portability/import_preview_dialog.dart:275`

### 3. Apply
- In `_buildSummaryRow`, wrapped `label` in `Flexible` with `maxLines: 1` and `TextOverflow.ellipsis`, replaced `Spacer` with fixed 8px spacing, and wrapped `value` in `Expanded` with `textAlign: TextAlign.end`, `maxLines: 1`, and `TextOverflow.ellipsis`.
- In the sensitive files warning header, wrapped the title `Text` in `Expanded`.
- Updated test assertion to target dialog title vs confirmation button (`findsNWidgets(2)`).
- **Verification**: `flutter analyze` produced zero issues, and all 5 widget tests in `import_preview_dialog_test.dart` passed cleanly without any layout assertions.

---

## Incident RLA-006: Interface Signature & EntityId Mismatches in ProjectArchiveServiceTest
### 1. Reason
During creation of `test/portability/project_archive_service_test.dart`, compilation failed due to:
1. `_InMemoryContentRepo` defining `@override Future<void> deleteFile(...)` and `deleteAllFilesForProject(...)` instead of the required `FileContentRepository.deleteContent(...)` and `deleteAllContentForProject(...)`.
2. Calling `EntityId.generate()`, which is not a defined factory on `EntityId` (the domain model uses direct constructor `EntityId(String)`).
3. Unused import `archive_exporter.dart`.

### 2. Log
- **Discovered**: AL14-PZ7 during `flutter analyze test/portability/project_archive_service_test.dart`.
- **Analyzer Trace**:
  - `error - Missing concrete implementations of 'FileContentRepository.deleteAllContentForProject' and 'FileContentRepository.deleteContent'`
  - `warning - The method doesn't override an inherited method ('deleteFile', 'deleteAllFilesForProject')`
  - `error - The method 'generate' isn't defined for the type 'EntityId'`

### 3. Apply
- Surgically updated `_InMemoryContentRepo` method names to `deleteContent` and `deleteAllContentForProject`.
- Replaced `EntityId.generate()` with const `EntityId('proj-export')`, `EntityId('proj-cancel')`, `EntityId('proj-share')`, etc.
- Removed unused import.
- **Verification**: `flutter analyze test/portability/project_archive_service_test.dart` produced zero issues.

---

## Incident RLA-007: Unmocked PathProvider Channel & Empty Project Precondition in Archive Service Test
### 1. Reason
Running `test/portability/project_archive_service_test.dart` resulted in 4 test failures:
1. `exportProject` failed with `MissingPluginException(No implementation found for method getTemporaryDirectory on channel plugins.flutter.io/path_provider)` because `ProjectArchiveService._getExportsDirectory()` calls `getTemporaryDirectory()`, which requires platform channel handling in headless widget tests.
2. `exportProject` and `shareProject` tests failed with `NomadException: Cannot export empty project (no workspace nodes found)` because `ArchiveExporter` enforces that an archive must have at least one file node.

### 2. Log
- **Discovered**: AL14-PZ7 during `flutter test test/portability/project_archive_service_test.dart`.
- **Test Trace**:
  - `MissingPluginException(...) on channel plugins.flutter.io/path_provider`
  - `NomadException: Cannot export empty project (no workspace nodes found)`

### 3. Apply
- In `setUp`, registered a mock channel handler for `plugins.flutter.io/path_provider` returning `tempDir.path` for `getTemporaryDirectory`.
- In `tearDown`, unregistered the mock handler.
- Added `seedProjectFiles(project)` helper to seed a valid root `index.html` node before testing export, cancel, share, and error handling.
- **Verification**: `flutter test test/portability/project_archive_service_test.dart` executed with all 7 tests passing cleanly (7/7).

---

## Incident RLA-008: Pre-Commit Static Analysis Lints & Redundant Dev Dependency
### 1. Reason
During the full-workspace pre-commit static analysis sweep (`flutter analyze`), 16 warnings/infos were reported:
1. `pubspec.yaml` contained a duplicate `archive: ^3.6.1` entry under `dev_dependencies` while already properly declared under `dependencies`.
2. `lib/portability/archive_exporter.dart` and `archive_importer.dart` threw non-const `DomainException` instances where `const DomainException(...)` is preferred.
3. `test/portability/archive_exporter_test.dart` instantiated multiple non-const `EntityId(...)` objects.

### 2. Log
- **Discovered**: AL14-PZ7 during full-app `flutter analyze`.
- **Analyzer Trace**:
  - `warning - The dev dependency on archive is unnecessary because there is also a normal dependency on that package - pubspec.yaml:26:3`
  - `info - Use 'const' with the constructor to improve performance - archive_exporter.dart, archive_importer.dart, archive_exporter_test.dart`

### 3. Apply
- Removed duplicate `archive: ^3.6.1` line from `dev_dependencies` in `pubspec.yaml`.
- Added `const` to all `DomainException` throws in `archive_exporter.dart` and `archive_importer.dart`.
- Converted test `EntityId` declarations and arguments to `const` in `archive_exporter_test.dart`.
- **Verification**: `flutter analyze` reports `No issues found!` (0 errors, 0 warnings, 0 lints), and all 22 portability tests pass cleanly.
