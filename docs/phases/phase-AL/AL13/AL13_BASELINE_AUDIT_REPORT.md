# AL-13 — Baseline Architecture Audit & Integration Protocol

**Milestone:** AL-13  
**Project:** Nomad  
**Baseline Release Tag:** `v-AL-12`  
**Baseline Commit:** `5b3e56c`  
**Date:** March 2026  
**Status:** Approved & Formally Accepted  

---

## 1. Executive Summary
This document establishes the authoritative baseline audit for Milestone AL-13 (Build Experience & App Identity).
AL-13 is an additive refinement of the existing Nomad build subsystem designed to deliver:
1. **Custom App Identity:** Developer-customized Application Display Name (`android:label`) and generated APK Filename (`*.apk`), with optional bidirectional synchronization and persistence.
2. **Developer-Controlled Build Environment Selection:** Explicit manual targeting of build execution backends (`remoteRunner` / Codespaces, `hostLocal` / Windows Workstation, `onDeviceCompanion` / Termux) with a strict zero-silent-fallback guarantee.

---

## 2. Exact Files Inspected (17 Core Subsystem Files)

| Subsystem | File Inspected | Role in AL-13 |
|---|---|---|
| **Build Provider Contract** | `apps/nomad_mobile/lib/android_build/providers/build_provider.dart` | `BuildProviderType`, `BuildCapabilities`, `BuildRequest`, `BuildProvider` interface |
| **Build Routing** | `apps/nomad_mobile/lib/android_build/providers/build_orchestrator.dart` | Multi-backend routing & `selectOptimalProvider([targetType])` |
| **Build State Notifier** | `apps/nomad_mobile/lib/android_build/android_build_controller.dart` | Build lifecycle notifier; exposes `targetProviderType` on `startBuild` |
| **Artifact Management** | `apps/nomad_mobile/lib/android_build/artifact_manager.dart` | APK file storage, pruning, listing, and SHA-256 validation |
| **Snapshot Materializer** | `apps/nomad_mobile/lib/android_build/project_materializer.dart` | Projects SQLite virtual workspace to disk for local compilation |
| **Build Result Model** | `apps/nomad_mobile/lib/android_build/build_result.dart` | Immutable result data class (`status`, `apkPath`, `log`, `errorMessage`) |
| **Domain Entity** | `packages/nomad_core/lib/src/domain/project.dart` | Core `Project` entity (`id`, `name`, `type`, timestamps) |
| **Database Schema** | `apps/nomad_mobile/lib/data/database/app_database.dart` | SQLite database schema v2 (`projects`, `file_nodes`) |
| **Project Persistence** | `apps/nomad_mobile/lib/data/repositories/local_project_repository.dart` | CRUD operations on projects table |
| **Project Mapper** | `apps/nomad_mobile/lib/data/mappers/project_mapper.dart` | Entity-to-row serialization |
| **Cloud Provider** | `apps/nomad_mobile/lib/android_build/providers/cloud_build_provider.dart` | Codespaces integration, in-memory project packaging, artifact download |
| **Cloud API Client** | `apps/nomad_mobile/lib/android_build/providers/cloud_build_api_client.dart` | REST client for Cloud Build API, health probe, SHA-256 headers |
| **Host Local Provider** | `apps/nomad_mobile/lib/android_build/providers/local_host_build_provider.dart` | Adapts local workstation Gradle builds to universal provider contract |
| **Local Build Service** | `apps/nomad_mobile/lib/android_build/android_build_service.dart` | Local process executor invoking Gradle on Windows/macOS/Linux |
| **Companion Provider** | `apps/nomad_mobile/lib/android_build/providers/companion_build_provider.dart` | Loopback HTTP client probing Termux/agent on `127.0.0.1:8089` |
| **Application Shell** | `apps/nomad_mobile/lib/app/app_shell.dart` | Composition root registering providers and UI sheets |
| **Diagnostics & History UI** | `apps/nomad_mobile/lib/ui/android/build_diagnostics_sheet.dart` & `build_history_sheet.dart` | User interface for monitoring builds, setting endpoints, exporting/installing APKs |

---

## 3. Existing Build Submission & Routing Lifecycle
1. User triggers build from UI (`AppShell._triggerAndroidBuild()`).
2. `AndroidBuildController.startBuild(projectId, {targetProviderType})` is invoked.
3. Controller notifies listeners (`BuildPhase.preparing` -> `BuildPhase.building`).
4. Controller passes `BuildRequest` to `BuildOrchestrator.build()`.
5. `BuildOrchestrator.selectOptimalProvider([targetType])` evaluates registered providers:
   - If `targetType` is `null`, it probes registered providers in priority order and selects the first available.
   - If `targetType` is specified, it probes matching providers. If the targeted provider is unavailable, it immediately returns `UnavailableFallbackProvider(explicitTarget: targetType)`.
   - **Crucial Finding:** The zero-silent-fallback guarantee is already native to `BuildOrchestrator`. No fallback to another provider occurs when an explicit target is given.

---

## 4. Current Artifact Naming Lifecycle
- Current storage point: `ArtifactManager.storeArtifact(projectId, sourceApkPath)`.
- Filename generation: `app-debug-$timestamp.apk` in `nomad_builds/<projectId>/`.
- Retention: `pruneOldArtifacts` keeps 3 newest `.apk` files per project.
- **AL-13 Enhancement:** Parameterize `storeArtifact` with an optional `customFileName` argument. The artifact will be stored under the custom name while retaining directory ownership validation, pruning, and SHA-256 verification.

---

## 5. Existing Project Configuration Persistence
- `AppDatabase` is at version 2, managing `projects` and `file_nodes`.
- Zero key-value or preferences storage package exists in `pubspec.yaml` (sqflite only).
- **AL-13 Decision:** Upgrade `AppDatabase` schema from v2 to v3 with two dedicated tables:
  1. `app_identity_settings`: (`project_id` PK, `display_name`, `apk_file_name`, `is_synced`).
  2. `build_environment_settings`: (`key` PK, `value`).
  This avoids introducing new third-party dependencies while preserving complete backward compatibility.

---

## 6. Manifest & Application Label Handling
- Manifest file path: `app/src/main/AndroidManifest.xml`.
- Starter templates contain `android:label="Nomad Android Lab"`, which is replaced during project creation with the project's initial name.
- **AL-13 Decision:** Inject custom display name dynamically at build time:
  - **Codespaces path (`CloudBuildProvider`):** In `_snapshotProjectFiles()`, replace `android:label="..."` in-memory before zip submission.
  - **Local Host path (`AndroidBuildService`):** In materialized filesystem snapshot, replace `android:label="..."` in `AndroidManifest.xml` before invoking Gradle.
  - **Invariant:** The project's stored files in SQLite and the original starter templates remain 100% untouched.

---

## 7. Current Windows & Termux Capability Status
- **Codespaces (`remoteRunner`):** Fully operational. Probes `/health` via `CloudBuildApiClient`. Full support for build submission, log streaming, and SHA-256 verified artifact downloads.
- **Windows Workstation (`hostLocal`):** Fully operational when Nomad runs on desktop OS (Windows, macOS, Linux). `LocalHostBuildProvider` invokes `AndroidBuildService`, which detects JDK 17/21 and executes `gradlew.bat assembleDebug`.
- **Termux (`onDeviceCompanion`):** Operational if the background daemon is running on `127.0.0.1:8089`. Probes `/api/v1/capabilities`. If the daemon is absent, reports `unavailableReason: Companion build agent is not running on 127.0.0.1:8089`.
- **Exposure Decision:** All three environments are selectable. If an environment is unavailable, Nomad will cleanly report the reason without falling back silently.

---

## 8. Protected Files & Components (Do Not Rewrite)
- `packages/nomad_core/lib/src/domain/project.dart` (Must not add Flutter dependencies or break immutable value semantics)
- `apps/nomad_mobile/lib/android_build/providers/build_orchestrator.dart` (Preserve routing and contract)
- `apps/nomad_mobile/lib/android_build/providers/cloud_build_api_client.dart` (Preserve HTTP wire protocol & SHA-256 headers)
- `apps/nomad_mobile/lib/android_build/artifact_delivery_service.dart` (Preserve SAF export and intent installation)
- All 5 AL-12 Android starter templates (`good_hours`, `memo`, `penny`, `progress`, `android_template`)

---

## 9. Test & Verification Plan
- **Unit Tests:**
  - `app_identity_settings_test.dart`: Normalization, synchronization, XML escaping, path validation.
  - `build_settings_repository_test.dart`: SQLite v3 migration, per-project isolation, global environment persistence.
- **Integration Tests:**
  - Build pipeline manifest patching (Codespaces + Local Host).
  - Artifact manager custom filename verification and retention.
  - Explicit environment selection with zero-silent-fallback on failure.
- **Regression:**
  - All 168+ existing tests in `nomad_core` and `nomad_mobile` must stay green.
