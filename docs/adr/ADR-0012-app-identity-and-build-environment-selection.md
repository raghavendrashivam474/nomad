# ADR-0012: Custom App Identity and Developer-Controlled Build Environment Selection

**Status:** Accepted  
**Date:** March 2026  
**Deciders:** Core Engineering Team  
**Milestone:** AL-13  

---

## Context
Nomad generates and compiles Android applications from five starter templates (AL-12) across remote Codespaces runners, local desktop hosts, and on-device companion daemons.
Developers require:
1. Direct control over the installed application name (`android:label`) and the generated APK artifact filename (`*.apk`).
2. Explicit, manual selection of the build execution backend without automatic or silent fallback.
3. Safe persistence of these settings without corrupting existing projects or introducing unnecessary external dependencies.

---

## Decision Drivers
- **Zero-Silent-Fallback:** If a developer chooses an environment (e.g., Codespaces) and it is unreachable, the system must fail transparently with actionable feedback rather than silently routing the build elsewhere.
- **Immutability of Templates & Projects:** Original starter templates and stored SQLite workspace files must not be permanently altered by build-time customization.
- **Security & Integrity:** APK filenames must be strictly sanitized against path traversal (`..`, `/`, `\`), and APK cryptographic SHA-256 verification must remain uncompromising.
- **Architectural Discipline:** Prefer extending existing mechanisms (`BuildOrchestrator`, `ArtifactManager`, `AppDatabase`) over introducing parallel systems or new database engines.

---

## Architectural Decisions

### 1. Build-Time Manifest Patching
Custom application display names are injected **at build snapshot generation time**, not during project creation or editing.
- For Cloud Builds (`CloudBuildProvider`), the label is replaced in-memory inside the generated file payload (`app/src/main/AndroidManifest.xml`) before streaming to the remote API.
- For Local Builds (`AndroidBuildService`), the label is updated in the temporary materialized build tree on disk before Gradle invocation.
- Stored project nodes in SQLite remain pristine.

### 2. Parameterized Artifact Storage
`ArtifactManager.storeArtifact()` is enhanced to accept an optional `customFileName` parameter.
- The custom filename is sanitized and validated (must end in `.apk`, no directory traversal, no special characters).
- Storage ownership validation, retention pruning (`maxRetainedPerProject = 3`), and SHA-256 integrity verification continue to operate unchanged.

### 3. Schema v3 Database Migration
`AppDatabase` is upgraded from version 2 to version 3 by introducing two tables:
- `app_identity_settings`: (`project_id TEXT PRIMARY KEY`, `display_name TEXT`, `apk_file_name TEXT`, `is_synced INTEGER`).
- `build_environment_settings`: (`key TEXT PRIMARY KEY`, `value TEXT`).
This provides transactional, persistent storage without introducing new dependencies like `shared_preferences`.

### 4. Reuse of Existing BuildOrchestrator Routing
`BuildOrchestrator.selectOptimalProvider([targetType])` already implements strict single-provider probing when an explicit target is supplied. We utilize this existing mechanism directly:
- When a developer selects an environment, its `BuildProviderType` is passed as `targetProviderType` to `AndroidBuildController.startBuild()`.
- If unavailable, `UnavailableFallbackProvider` surfaces the exact failure reason without attempting fallback.

---

## Consequences

### Positive
- Developers gain complete personalization over their app's identity and download names.
- Zero changes to `nomad_core` or AL-12 templates.
- Strict backward compatibility: existing projects without custom settings default to their project name and continue building normally.
- Full architectural compliance with Nomad's safety and testing standards.

### Negative / Trade-offs
- Database version increment requires running migration on existing installations (handled seamlessly in `onUpgrade`).
