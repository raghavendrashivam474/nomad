# AL-10 Baseline Audit: Mobile Artifact Delivery & Installation

**Sprint:** AL-10 — Complete Mobile Artifact Delivery & Installation  
**Baseline:** v-AL-9 (commit `12d7be1`)  
**Branch:** `feature/AL10-mobile-artifact-delivery`  
**Date:** 2026-12-21  
**Author:** Product & Platform Engineering Handover  

---

## 1. Repository State & Baseline Confirmation

- **Baseline Commit:** `12d7be1` (Milestone AL-9: Reliability, Real-Device Validation & Product Readiness)
- **Tag:** `v-AL-9` present in repository history
- **Current Branch:** `feature/AL10-mobile-artifact-delivery`
- **Working Tree:** Clean; no unstaged or conflicting changes
- **Key Discovery:** Dart domain entities reside in `packages/nomad_core`, while the build pipeline, providers, artifact management, and UI reside in `apps/nomad_mobile/lib/android_build/`.

---

## 2. Existing Artifact Storage API (`ArtifactManager`)

- **File Location:** `apps/nomad_mobile/lib/android_build/artifact_manager.dart`
- **Base Storage Path:**
  `Directory.systemTemp/nomad_builds/<projectId>/`
  On Android devices, this resolves to the application's private cache partition:
  `/data/user/0/com.nomadlab.nomad_mobile/cache/nomad_builds/<projectId>/`
- **Current File Naming Scheme:** `app-debug-<microsecondsSinceEpoch>.apk`
- **Existing Public API:**
  - `Future<ApkArtifact> storeArtifact({required EntityId projectId, required String sourceApkPath})`
  - `Future<List<ApkArtifact>> listArtifacts(EntityId projectId)` (Sorted newest first)
  - `Future<ApkArtifact?> getLatestArtifact(EntityId projectId)`
  - `Future<void> pruneOldArtifacts(EntityId projectId)`
  - `Future<void> clearProjectArtifacts(EntityId projectId)`
  - `Directory getProjectDir(EntityId projectId)`

---

## 3. Existing Artifact Metadata & Model Persistence

- **Artifact Model (`ApkArtifact`):**
  - `EntityId projectId`
  - `String filePath`
  - `int byteSize`
  - `DateTime modifiedAt`
  - Getters: `fileName` (basename of file), `formattedSize` (human-readable KB/MB)
- **Persistence Mechanism:**
  - Filesystem-driven. `listArtifacts()` dynamically enumerates `*.apk` in `getProjectDir(projectId)` and reads `FileStat`.
  - No secondary SQLite artifact table currently exists or is required for single-device storage, preserving single-source-of-truth filesystem semantics.

---

## 4. Current Retention Behavior

- Managed by `ArtifactManager.pruneOldArtifacts(projectId)`.
- Default retention limit: `maxRetainedPerProject = 3`.
- Whenever a new artifact is stored via `storeArtifact()`, all artifacts for that project are listed, sorted by modification time descending, and any artifacts beyond index 2 (the 4th and older) are permanently deleted from disk.
- **AL-10 Constraint:** Exporting, sharing, or inspecting an artifact must never unintentionally trigger pruning or violate this retention guarantee.

---

## 5. Current ADB Installation Flow

- **File Location:** `apps/nomad_mobile/lib/android_build/adb_service.dart`
- **Mechanism:** Shell-based ADB execution:
  `adb -s <serial> install -r <apkPath>`
- **UI Entry Point:** `BuildDiagnosticsSheet` (`apps/nomad_mobile/lib/ui/android/build_diagnostics_sheet.dart`)
- **Status:** Functional for host-connected devices, but completely inaccessible for a standalone Android user holding a tablet or phone without a developer workstation.
- **Requirement:** Must be fully preserved alongside native on-device installation.

---

## 6. Existing Android Platform & Native Channel Architecture

- **Manifest:** `apps/nomad_mobile/android/app/src/main/AndroidManifest.xml`
  - Currently contains only `android.permission.INTERNET`.
  - Missing `REQUEST_INSTALL_PACKAGES` permission.
  - Missing `FileProvider` XML metadata and content provider declaration.
- **MainActivity:** `apps/nomad_mobile/android/app/src/main/kotlin/com/nomadlab/nomad_mobile/MainActivity.kt`
  - Standard empty `FlutterActivity` subclass.
  - Zero custom MethodChannels registered.
- **Gradle Config:** `apps/nomad_mobile/android/app/build.gradle.kts`
  - Java 17 compatibility.
  - Targets default Flutter SDK levels (`minSdk = 21`, `targetSdk = 34/35`).
- **Dependencies (`pubspec.yaml`):**
  - Includes `path_provider`, `crypto`, `path`, `uuid`, `sqflite`.
  - No bloated third-party share/installer packages. We will utilize a lean, native Android platform channel or minimal scoped integration.

---

## 7. Existing UI Entry Points

- **`BuildDiagnosticsSheet`:** Currently the only location displaying artifact path and ADB install triggers.
- **`WorkspaceView`:** Has a Build APK trigger button, but no build history / artifact management navigation.
- **Need for AL10-04:** A dedicated, user-facing Build History & Artifact Management modal/panel accessible directly from the Workspace for the active project.

---

## 8. Relevant Test Suite Baseline

- `apps/nomad_mobile/test/android_build/artifact_manager_test.dart`: Tests retention and listing.
- `apps/nomad_mobile/test/ui/android/build_diagnostics_sheet_test.dart`: Tests ADB sheet rendering and mock device installation.
- `apps/nomad_mobile/test/android_build/providers/cloud_build_provider_test.dart`: Tests SHA-256 download verification.
- **Regression Suite:** All 48 existing test suites in `apps/nomad_mobile/test` pass cleanly on baseline.

---

## 9. Identified Integration Gaps (The AL-10 Roadmap)

1. **Gap 1 (SAF / Storage Export):** No mechanism exists to stream or copy the verified APK from the internal app cache directory to public external user storage (Downloads or user-picked SAF destination).
2. **Gap 2 (Native Installation):** Android's `PackageInstaller` requires a `content://` URI served via an AndroidX `FileProvider` with `FLAG_GRANT_READ_URI_PERMISSION`, plus the `REQUEST_INSTALL_PACKAGES` permission flow.
3. **Gap 3 (Native Sharing):** No `ACTION_SEND` intent dispatcher with scoped content URIs and `application/vnd.android.package-archive` MIME type.
4. **Gap 4 (Artifact Management UI):** No user-friendly build history screen displaying timestamp, size, hash, and action buttons (Export, Install, Share, Delete).
5. **Gap 5 (Lifecycle Reliability):** Missing graceful handling of file eviction, missing artifacts, permission denials, and installation cancellations.