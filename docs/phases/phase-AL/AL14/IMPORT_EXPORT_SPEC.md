# AL-14 · Import & Export Pipeline Specification

---

## 1. Import Flow
1. **SAF Pick**: User invokes "Import Project" -> Native document picker returns ZIP file path / stream.
2. **Inspect & Preview**:
   - Inspect ZIP structure without full extraction.
   - Detect project type and root directory.
   - Calculate file count, uncompressed size, and detect sensitive file warnings.
   - Display **Import Preview Dialog** with editable project name.
3. **Staging Extraction**:
   - Extract valid files into an isolated temporary directory: `<systemTemp>/nomad_import_<uuid>/`.
   - Validate structure against project type.
4. **SQLite & Storage Commit**:
   - Generate new unique `EntityId` for the project and each `FileNode`.
   - Create folder nodes and file nodes in `WorkspaceRepository`.
   - Write file contents via `FileContentRepository`.
5. **Rollback Guarantee**:
   - If any step fails, delete staging temp folder, delete project from SQLite, and delete any written workspace files.

---

## 2. Export Flow
1. **Initiate**: User selects "Export Project as ZIP" from Projects menu or Workspace.
2. **Snapshot**: Enumerate all `FileNode` records for `projectId` from `WorkspaceRepository`.
3. **Exclusion Filter**:
   - Exclude: `.git/`, `node_modules/`, `.gradle/`, `build/`, `.dart_tool/`, `*.apk`, `*.aab`.
   - Include: All source code, assets, manifests, gradle wrappers (`gradlew`, `gradle-wrapper.jar`), configs (`.gitignore`, `.editorconfig`).
4. **Metadata Generation**: Generate `nomad-project.json` with format version 1 and project descriptor.
5. **ZIP Creation**: Construct ZIP in temp cache file: `<temp>/<sanitized_project_name>.zip`.
6. **SAF Save / Share**: Hand off to native SAF `ACTION_CREATE_DOCUMENT` or share sheet.
7. **Cleanup**: Remove temporary export ZIP file.