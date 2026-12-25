# AL-14 · Architecture Specification

- **Module**: Project Portability & Workspace Reliability
- **Baseline**: v-AL-13.1 (`6ac18a2`)

---

## 1. Logical Architecture

```text
+-------------------------------------------------------------+
|                      Projects UI / AppBar                   |
|          [Import ZIP Action]       [Export ZIP Action]      |
+-----------------------------+-------------------------------+
                              |
                              v
+-------------------------------------------------------------+
|                ProjectArchiveService (Coordination)         |
|   - Coordinates SAF picking / saving                        |
|   - Manages temporary staging directory lifecycle           |
|   - Enforces rollback on validation or extraction failure   |
+-----------------------------+-------------------------------+
         |                                           |
         v                                           v
+-----------------------+                 +-----------------------+
|    ArchiveImporter    |                 |    ArchiveExporter    |
| - Inspect & Detect    |                 | - Snapshot workspace  |
| - Security Validation |                 | - Filter exclusions   |
| - Stage & Extract     |                 | - Generate metadata   |
| - Persist into SQLite |                 | - Compress to ZIP     |
+-----------------------+                 +-----------------------+
         |                                           |
         +--------------------+----------------------+
                              |
                              v
+-------------------------------------------------------------+
|                Authoritative Core Repositories              |
|   ProjectRepository · WorkspaceRepository · ContentRepo     |
+-------------------------------------------------------------+

```

---

## 2. Key Components

1. **`ProjectArchiveService`**: High-level coordinator between UI, SAF channels, and the importer/exporter.
2. **`ArchiveImporter`**:
* Inspects ZIP headers and structure in memory / temp staging.
* Detects Type A (Nomad metadata `nomad-project.json`) vs Type B (Ordinary Web / Android project).
* Validates security rules (Zip Slip, Zip Bomb, recursion limits).
* Extracts into isolated staging directory.
* Writes to SQLite and `FileContentRepository`.


3. **`ArchiveExporter`**:
* Walks `WorkspaceRepository` for a given `projectId`.
* Resolves relative file paths.
* Applies exclusion rules (`.git`, `build/`, `.gradle/`, `node_modules/`, etc.).
* Adds root `nomad-project.json` descriptor.
* Produces ZIP in temp directory and exports via SAF.