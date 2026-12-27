# IMPORT INTEGRATION SPECIFICATION
## MS-AL14.1: Projects-Level ZIP Import Integration

### 1. Integration Scope
Bridges the existing AL-14 archive engine (`ProjectArchiveService`, `ArchiveImporter`, `UntrustedArchiveValidator`) directly into the Projects view (`ProjectsView`), providing a primary entry point alongside "Create New Project".

### 2. Entry Points
1. **Primary Header Action**:
   - In `ProjectsView` AppBar actions, provide an "Import ZIP" button with `Key('import_project_button')` and tooltip "Import ZIP Archive".
2. **Empty State Action**:
   - In empty project placeholder, provide an `OutlinedButton.icon` with `Key('import_empty_state_button')`.
3. Both trigger `_importArchive()`.

### 3. Archive Processing Pipeline
1. `_archiveService.pickAndInspectArchive()`:
   - Invokes native SAF document picker (`com.nomadlab.nomad_mobile/artifact_delivery` -> `pickZipArchive`).
   - Copies chosen file to staging cache directory.
   - Runs `ArchiveImporter.inspectArchive()` and `UntrustedArchiveValidator`.
   - Returns `StagedArchive` or null if cancelled.
2. `ImportPreviewDialog.show()`:
   - Displays project name, type, file count, total uncompressed size, and any security/sensitive file warnings.
   - Allows user to change proposed project name or project type if ambiguous.
3. User confirmation:
   - If cancelled/dismissed: invokes `_archiveService.discardStagedArchive(staged)` and returns cleanly.
   - If confirmed: proceeds to execution.
4. `_archiveService.executeImport()`:
   - Extracts files safely, generating fresh entity IDs.
   - Saves to `WorkspaceRepository` and `FileContentRepository`.
   - Creates project record in `ProjectRepository`.
   - Cleans up staged cache file.
   - Triggers Projects list refresh.
