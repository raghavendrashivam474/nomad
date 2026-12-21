# Nomad — Repository Map & Architecture Index

> **Notice for Contributors & Engineers:**  
> This document is a living architecture index. **Whenever a sprint introduces or moves significant subsystems, models, platform channels, or APIs, update this index as part of that sprint's deliverables.**

---

## 1. High-Level Workspace Architecture

Nomad is a mobile-first IDE and local/remote build system for Android and Web. The repository is organized as a polyrepo workspace containing mobile Flutter client code, shared core domain logic, cloud build microservices, and experimental prototypes.

```text
nomad/
├── apps/
│   └── nomad_mobile/        # Flutter client app (Phone & Tablet UI, build orchestrator, ADB)
├── packages/
│   └── nomad_core/          # Shared Dart domain layer (Entities, Repositories, Interfaces)
├── cloud-build-api/         # FastAPI backend accepting remote build requests & dispatching jobs
├── cloud-build-worker/      # Dockerized build container running Gradle / Android SDK in sandbox
├── experiments/             # Prototypes & spikes (companion agent, on-device Termux PoCs)
├── docs/                    # Architectural Decision Records (ADRs) & Phase milestone archives
└── scripts/                 # Maintenance & dev scripts
```

---

## 2. Directory Breakdown & Subsystem Owners

### 2.1 `packages/nomad_core/` (Pure Dart Domain Layer)
*Zero Flutter dependencies. Pure business logic, value objects, and repository contracts.*

- `lib/src/domain/project.dart`: Project entity, metadata, templates.
- `lib/src/domain/file_node.dart`: Workspace virtual file tree node (`FileNodeType.file`, `directory`).
- `lib/src/domain/workspace_repository.dart`: Contract for persisting project file trees.
- `lib/src/domain/file_content_repository.dart`: Contract for reading/writing binary and string contents.
- `lib/src/identifiers/unique_id.dart`: Strongly-typed UUID wrapper (`EntityId`).
- `lib/src/errors/nomad_exception.dart`: System-wide exception taxonomy.

### 2.2 `apps/nomad_mobile/` (Flutter Mobile Client)
*The primary product interface running on Android and desktop.*

#### `lib/android_build/` (Build Pipeline & Artifact Subsystem)
- **`artifact_manager.dart`**: Responsible for storing, listing, and pruning built APKs.
  - Path: `Directory.systemTemp/nomad_builds/<projectId>/app-debug-<timestamp>.apk`
  - Retention: Default keeps 3 newest APKs per project (`pruneOldArtifacts`).
- **`build_result.dart`**: Immutable model `BuildResult` (`status`, `apkPath`, `log`, `duration`, `errorMessage`).
- **`android_build_controller.dart`**: `ChangeNotifier` coordinating builds, concurrency locks, and build phases (`idle`, `preparing`, `building`, `success`, `failure`, `timeout`, `cancelled`).
- **`adb_service.dart`**: Discovers connected ADB devices and invokes APK install over shell (`adb install -r`).
- **`project_materializer.dart`**: Materializes virtual project files from SQLite into temporary disk tree for Gradle builds.
- **`build_error_classifier.dart`**: Classifies raw Gradle/Android compiler outputs into actionable user feedback.

#### `lib/android_build/providers/` (Build Provider Architecture)
- **`build_provider.dart`**: Universal `BuildProvider` abstract interface (`getCapabilities()`, `build()`, `cancel()`).
- **`build_orchestrator.dart`**: Router selecting optimal provider (`hostLocal`, `onDeviceCompanion`, `remoteRunner`) with strict zero-silent-fallback guarantees.
- **`cloud_build_provider.dart`**: Interacts with Cloud Build API; streams logs, downloads APK, verifies SHA-256 integrity, stores via `ArtifactManager`.
- **`cloud_build_api_client.dart`**: Low-level HTTP client for health checks, build submission, polling, and streaming artifact downloads.
- **`local_host_build_provider.dart`**: Invokes Gradle on the host system (desktop mode).
- **`companion_build_provider.dart`**: Invokes Termux loopback companion agent on-device (`127.0.0.1:8089`).

#### `lib/ui/` (User Interface)
- `ui/android/build_diagnostics_sheet.dart`: Modal bottom sheet displaying build logs, cloud server config, and ADB device installation controls.
- `ui/workspace_view.dart`: Main workspace IDE screen with code editor, file tree, preview, and build action buttons.
- `ui/activity/`: Live Activity panel for logging runtime web preview events and errors.
- `ui/editor_view.dart` & `editor/`: Code editor, syntax highlighting, accessory bar.

#### `android/` (Android Native Host Shell)
- `android/app/src/main/AndroidManifest.xml`: Android app manifest (permissions, main activity declaration).
- `android/app/src/main/kotlin/com/nomadlab/nomad_mobile/MainActivity.kt`: `FlutterActivity` Android entry point.
- `android/app/build.gradle.kts`: Android build config (Java 17, AGP, Gradle plugins).

---

## 3. Remote Build Pipeline Flow

```text
[User triggers build]
        │
        ▼
AndroidBuildController.startBuild(projectId)
        │
        ▼
BuildOrchestrator.build(request)
        │
        ▼ (e.g., CloudBuildProvider)
CloudBuildApiClient.submitBuild() ──► POST /api/v1/builds (Cloud Build API)
        │                                     │
        │   Polling GET /api/v1/builds/{id}   ▼
        │                             Worker compiles APK
        ▼
CloudBuildApiClient.downloadArtifact()
        │
        ▼
Verify SHA-256 Checksum against server header/metadata
        │
        ▼
ArtifactManager.storeArtifact()
        │
        ▼
Directory.systemTemp/nomad_builds/<projectId>/app-debug-<timestamp>.apk
        │
        ▼ (Pruning keeps 3 latest APKs)
```

---

## 4. Sprint-by-Sprint Update Guide

When working on a sprint:
1. If you add a new platform channel, list its channel name and Kotlin/Dart boundary in this index.
2. If you add a UI view (e.g., Build History Screen), add it under `lib/ui/`.
3. If you introduce new models or database tables, document their location.
4. Keep file paths exact so search tools and onboarding developers find them instantly.
## Sprint AL-10: Mobile Artifact Delivery (status: implemented, device validation open)
- Docs: `docs/phases/phase-AL/AL10/` (audit, plan, integration guide, defect register, test report, completion report)
- Native: `MainActivity.kt` (SAF export, FileProvider install, share), `res/xml/nomad_file_paths.xml`
- Dart: `lib/android_build/artifact_delivery_service.dart`, `lib/android_build/artifact_manager.dart` (`deleteArtifact`)
- UI: `lib/ui/android/build_history_sheet.dart`; entry points in `build_diagnostics_sheet.dart` and `workspace_view.dart`
### Sprint AL-10.1 — Artifact Storage Alignment & Android Delivery Verification
* **Type:** Post-Release Corrective Engineering Sprint
* **Branch:** `fix/AL10-artifact-storage-alignment` | **Release Tag:** `v-AL-10.1`
* **Directory:** `docs/phases/phase-AL/AL10.1/`
* **Key Documents:**
  - `AL10.1_BASELINE_AUDIT.md` — Verified baseline and construction-point audit
  - `AL10.1_IMPLEMENTATION_REPORT.md` — Root cause and engineering corrections
  - `AL10.1_NATIVE_TEST_REPORT.md` — Native JUnit validation test results
  - `AL10.1_DEVICE_VALIDATION.md` — Physical-device verification protocol
  - `AL10.1_DEFECT_REGISTER.md` — DEF-AL10-01/02/03 resolutions
  - `SPRINT_COMPLETION_REPORT.md` — Final acceptance summary

