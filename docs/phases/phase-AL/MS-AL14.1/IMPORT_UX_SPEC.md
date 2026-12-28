# IMPORT UX SPECIFICATION
## MS-AL14.1: Import Lifecycle, Progress, Cancellation & Completion

### 1. Lifecycle Stages
The user must receive transparent feedback through five progressive stages:
1. **Inspection**: *"Inspecting archive…"*
2. **Validation**: *"Checking archive safety…"*
3. **Extraction**: *"Extracting project files…"*
4. **Project Creation**: *"Creating Nomad project…"*
5. **Finalization**: *"Finalizing import…"*

### 2. Progress & Guard Requirements
- While an import is executing, `ProjectsView` must guard against duplicate taps or multiple file pickers (`_isImporting` boolean lock).
- Display a modal or sheet progress dialog (`ImportProgressDialog`) indicating the active stage.
- Progress updates must reflect real milestones; no fabricated percentages.

### 3. Cancellation & Rollback
- Cancellation during inspection/preview: Discards staged archive file immediately.
- Cancellation during extraction: Deletes staged temp files and cancels database writes.
- If cancellation is requested after files are already written, trigger rollback of newly created nodes and project record.

### 4. User-Facing Error Messages
Translate domain exceptions into clear user-facing guidance:
- Malicious paths / Zip Slip -> *"Archive rejected: Contains unsafe file paths."*
- Exceeds size limit -> *"Archive rejected: Uncompressed size exceeds 150 MB limit."*
- Corrupt archive -> *"Unable to read ZIP archive: File may be corrupt or encrypted."*
- Generic failures -> Clean description without leaking internal stack traces.

### 5. Completion Experience (C5 Locked Decision)
A successful import **must not** automatically replace or open into the workspace without user consent.
1. Display an `ImportCompletionDialog` or modal with:
   - Title: **Project imported successfully**
   - Subtitle: **Your project is ready in Nomad.**
   - Details Card: Project Name, Project Type, and "Imported" badge.
   - Primary Action: **Open Project** (`Key('open_imported_project_button')`).
   - Secondary Action: **Done / Stay in Projects** (`Key('dismiss_import_success_button')`).
2. If the user clicks **Open Project**, invoke `onProjectSelected(importedProject)`.
3. If the user dismisses or clicks **Done**, stay on the `ProjectsView` where the new project card is now visible in the list.
