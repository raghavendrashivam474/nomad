# Existing Infrastructure Audit — AL-5 Cloud Build Foundation

> **Status:** Complete (CB-01.1)
> **Baseline commit:** `369af5a` on `main`
> **Audit date:** 2026-12-19
> **Auditor:** Automated sweep + manual review

---

## 1. Repository Baseline

| Field | Value |
| :--- | :--- |
| Repository | `C:\Users\ragha\nomad-mf0\nomad` |
| Branch (base) | `main` |
| Commit | `369af5a80e8c7e9d51e1a7fb9f4f94e9d727eba9` |
| Working tree | clean (at baseline) |
| Dev branch | `feature/AL5-cloud-build-foundation` |

---

## 2. Companion Agent

The companion agent is a Dart/Shelf HTTP server that runs locally on the device via Termux.

| Item | Finding |
| :--- | :--- |
| Entry point | `experiments/android_lab_on_device/companion_agent/agent.dart` |
| HTTP framework | Dart Shelf |
| Listening address | `127.0.0.1:1024` |
| Setup script | `experiments/android_lab_on_device/companion_agent/setup_termux.sh` |
| Discovered routes | `/api/v1/capabilities`, `/api/v1/builds`, `/api/v1/builds/`, `/status`, `/artifact`, `/cancel`, `/api/v1/builds/current/cancel` |
| Provider (mobile side) | `apps/nomad_mobile/lib/android_build/providers/companion_build_provider.dart` |

### Key observations
- The agent lives under `experiments/`, indicating it was developed as part of the Android Lab research track.
- The mobile app communicates with it through `CompanionBuildProvider`.
- The `setup_termux.sh` script handles Termux environment bootstrapping.

---

## 3. Android Build Template

The Nomad app itself is an Android Flutter app. The build template for *user projects* is stored as assets.

| Item | Finding |
| :--- | :--- |
| Nomad app Gradle (root) | `apps/nomad_mobile/android/build.gradle.kts` |
| Nomad app Gradle (app) | `apps/nomad_mobile/android/app/build.gradle.kts` |
| Settings | `apps/nomad_mobile/android/settings.gradle.kts` |
| Gradle DSL | **Kotlin DSL** (`.kts`) |
| Gradle wrapper version | 9.1.0 |
| AGP version | 9.0.1 |
| Kotlin version | 2.3.20 |
| Java compatibility | 17 |
| compileSdk | `flutter.compileSdkVersion` |
| minSdk | `flutter.minSdkVersion` |
| targetSdk | `flutter.targetSdkVersion` |
| Template assets dir | `apps/nomad_mobile/assets/gradle_wrapper/` |
| Template has gradlew | True |
| Template has wrapper | True |

### Key observations
- The template assets directory contains a Gradle wrapper that can be materialized into user projects.
- Gradle 9.1.0 is very recent — the cloud environment must support this version.
- Kotlin DSL means the cloud worker must handle `.kts` files, not Groovy.

---

## 4. Build Execution

| Item | Finding |
| :--- | :--- |
| Build service | `apps/nomad_mobile/lib/android_build/android_build_service.dart` |
| Gradle invocation | `gradlew assembleDebug` with a bounded timeout. On success, stores the APK via `ArtifactManager`, and cleans up the temp directory regardless of outcome. Command, arguments, and working directory are hardcoded (no user-supplied shell input accepted). |
| Error classifier | `apps/nomad_mobile/lib/android_build/build_error_classifier.dart` |
| Termux setup | `experiments/android_lab_on_device/companion_agent/setup_termux.sh` |
| POC experiments | `experiments/android_lab_on_device/poc01` through `poc07` |

### Key observations
- `AndroidBuildService` is the core execution layer that invokes Gradle.
- `BuildErrorClassifier` categorizes build failures — reusable for cloud error reporting.
- The POC directory contains a progressive research trail (native → JVM → Gradle → pipeline → Compose → benchmarks).
- Termux-specific paths and environment assumptions are embedded in the setup script and service.

---

## 5. Build Orchestration

| Item | Finding |
| :--- | :--- |
| BuildController | `apps/nomad_mobile/lib/android_build/android_build_controller.dart` |
| BuildOrchestrator | `apps/nomad_mobile/lib/android_build/providers/build_orchestrator.dart` |
| BuildProvider (base) | `apps/nomad_mobile/lib/android_build/providers/build_provider.dart` |
| CompanionBuildProvider | `apps/nomad_mobile/lib/android_build/providers/companion_build_provider.dart` |
| LocalHostBuildProvider | `apps/nomad_mobile/lib/android_build/providers/local_host_build_provider.dart` |
| ArtifactManager | `apps/nomad_mobile/lib/android_build/artifact_manager.dart` |
| UI integration | `apps/nomad_mobile/lib/ui/workspace_view.dart` |
| Diagnostics UI | `apps/nomad_mobile/lib/ui/android/build_diagnostics_sheet.dart` |

### Architecture pattern
The build system uses a **provider pattern** with multiple execution backends:
1. `BuildProvider` — abstract base / interface
2. `CompanionBuildProvider` — delegates to the Termux companion agent
3. `LocalHostBuildProvider` — direct local execution
4. `BuildOrchestrator` — coordinates lifecycle, state, and provider selection
5. `AndroidBuildController` — higher-level controller exposed to the UI

### Key observations
- The provider abstraction already supports multiple backends — a cloud provider would fit naturally.
- `BuildOrchestrator` manages build state transitions and progress.
- `ArtifactManager` handles APK discovery, validation, and storage.
- The cloud worker does **not** need to replicate the full provider/orchestrator stack — it only needs to replicate the *execution* portion that the companion agent currently handles.

---

## 6. Dependencies & Environment

| Dependency | Version | Notes |
| :--- | :--- | :--- |
| Gradle | 9.1.0 | Wrapper-based, must match in cloud env |
| AGP | N/A | Android Gradle Plugin |
| Kotlin | N/A | Kotlin DSL for Gradle |
| Java | 17 | JDK compatibility target |
| Android SDK compileSdk | N/A | Must be installed in cloud env |
| Dart | (Flutter) | Agent and orchestration layer |
| Shelf | (pub) | HTTP server for companion agent |

---

## 7. Test Coverage

| Area | Test file(s) |
| :--- | :--- |
| Build controller | `test/android_build/android_build_controller_test.dart` |
| Artifact manager | `test/android_build/artifact_manager_test.dart` |
| Build error classifier | `test/android_build/build_error_classifier_test.dart` |
| Build result | `test/android_build/build_result_test.dart` |
| Project materializer | `test/android_build/project_materializer_test.dart` |
| Build orchestrator | `test/android_build/providers/build_orchestrator_test.dart` |
| Companion + orchestrator integ. | `test/android_build/providers/companion_and_orchestrator_integration_test.dart` |
| ADB service | `test/android_build/adb_service_test.dart` |
| Companion agent provider | `experiments/android_lab_on_device/companion_agent/companion_provider_test.dart` |
| POC experiments (01–07) | `experiments/android_lab_on_device/poc*/poc*_test.dart` |
| Android template config | `test/data/templates/android_template_config_test.dart` |
| Android template | `test/data/templates/android_template_test.dart` |
| Workspace build UI | `test/ui/workspace_android_build_test.dart` |
| Build diagnostics UI | `test/ui/android/build_diagnostics_sheet_test.dart` |

**Total test files discovered:** 48

---

## 8. Known Limitations

- Builds execute on-device via Termux, causing resource contention and UI lag.
- The companion agent runs on `127.0.0.1` — not accessible from outside the device.
- Termux environment setup is manual (`setup_termux.sh`).
- No cloud execution path currently exists.
- Gradle 9.1.0 requires a compatible JDK (likely 17+).

---

## 9. Reusable Components (Preliminary)

See `REUSE_MATRIX.md` for the full classification.

| Component | Reuse class | Confidence |
| :--- | :--- | :--- |
| Gradle wrapper template | Direct | High |
| Project materializer | Adaptable | High |
| Build error classifier | Adaptable | High |
| Artifact validation | Direct/Adaptable | High |
| Build state model | Conceptual | Medium |
| Companion agent (Shelf) | Local only | N/A |
| Termux setup script | Local only | N/A |

---

## 10. Documentation Trail

The Android Lab has extensive prior documentation across AL-0 through AL-4:

| Phase | Documents | Location |
| :--- | :--- | :--- |
| Sprint AL-0 | 5 | `docs/phases/phase-AL/sprintAL-0/` |
| Sprint AL-1 | 7 | `docs/phases/phase-AL/sprintAL-1/` |
| AL-2 | 13 | `docs/phases/phase-AL/android_lab/AL-2/` |
| AL-3 | 13 | `docs/phases/phase-AL/android_lab/AL-3/` |
| AL-4 | 8 | `docs/phases/phase-AL/android_lab/AL-4/` |
| MS-AL4-MERGE | 6 | `docs/phases/phase-AL/android_lab/MS-AL4-MERGE/` |
| **AL-5** | **(this)** | `docs/phases/phase-AL/AL5/` |

**Total prior Phase AL documents:** 52+

---

_Audit generated by AL-5 Block 3 automated inspection._
_Manual review and refinement expected before CB-01.2 sign-off._