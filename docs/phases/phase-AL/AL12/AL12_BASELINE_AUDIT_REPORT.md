# AL-12 Baseline Audit & Investigation Report

**Project:** Nomad  
**Milestone:** AL-12 — Android Starter Templates & Project Creation  
**Baseline Tag:** `v-AL-11.0`  
**Baseline Commit:** `da07209`  
**Branch:** `feature/AL12-android-starter-templates`  
**Date:** March 2025  
**Author:** Junior Developer  

---

## 1. Executive Summary
This audit inspects the exact components governing project creation, generation, and Android build materialization in Nomad as of baseline `v-AL-11.0`. The purpose is to verify all integration points for introducing four additional Android starter templates (**Memo**, **Penny**, **Progress**, **GoodHours**) alongside the default **Counter Demo**, while strictly protecting the Web boilerplate and the AL-11 build pipeline.

---

## 2. Exact Files Inspected
| File / Path | Layer / Role | Baseline Status |
|---|---|---|
| `apps/nomad_mobile/lib/ui/projects_view.dart` | UI / Project Creation Orchestrator | Verified; contains `_createProjectDialog` and `_createAndroidProjectFiles`. |
| `apps/nomad_mobile/lib/data/templates/web_template.dart` | Data / Web Starter Boilerplate | Verified; static HTML/CSS/JS constants. **Strictly protected.** |
| `apps/nomad_mobile/lib/data/templates/android_template.dart` | Data / Base Android Gradle & Manifest Skeleton | Verified; 7 static text files with pinned versions. |
| `apps/nomad_mobile/lib/data/templates/android_template_config.dart` | Data / Counter Demo Generator | Verified; customizes package, app name, and Compose counter screen. **Default preserved.** |
| `apps/nomad_mobile/lib/data/repositories/local_project_repository.dart` | Repository / SQLite Project CRUD | Verified; persists metadata via `sqflite`. |
| `apps/nomad_mobile/lib/android_build/android_build_service.dart` | Build / Local Materialization & Gradle Runner | Verified; writes SQLite nodes to disk, runs `./gradlew assembleDebug`. |
| `cloud-build-worker/src/materializer.py` | Worker / Workspace Materialization | Verified; normalizes paths, overlays user files, handles Kotlin source detection. |
| `cloud-build-worker/src/worker.py` | Worker / CLI & Gradle Runner | Verified; runs build, verifies output APK, hashes artifacts. **Protected.** |
| `apps/nomad_mobile/test/data/templates/android_template_test.dart` | Test / Android Template Unit Tests | Verified; 8 tests passing. |
| `apps/nomad_mobile/test/data/templates/android_template_config_test.dart` | Test / Config Unit Tests | Verified; 5 tests passing. |

---

## 3. Existing Project Creation Flow
1. User invokes `_createProjectDialog` from `ProjectsView`.
2. Dialog captures `Project Name` and `Project Type` (`web` or `android`).
3. `_createProject` generates an `EntityId`, persists the project metadata, and branches:
   - **Web**: Directly creates `FileNode` entries for `index.html`, `style.css`, and `script.js` populated from `WebTemplate`.
   - **Android**: Delegates to `_createAndroidProjectFiles`.

---

## 4. Existing Counter Demo Generation Flow
1. `_createAndroidProjectFiles` instantiates `AndroidTemplateConfig(appName, greetingText, includeCounterComponent: true)`.
2. Calls `generateFiles()`, which:
   - Clones `AndroidTemplate.files` (7 base files).
   - Injects sanitized project name into `settings.gradle.kts`.
   - Injects `namespace` and `applicationId` into `app/build.gradle.kts`.
   - Injects app label into `AndroidManifest.xml`.
   - Renders `MainActivity.kt` containing `HelloNomadScreen` (the interactive Compose counter).
3. `_createAndroidProjectFiles` dynamically creates parent directory `FileNode`s, then leaf file `FileNode`s, and writes content to SQLite via `FileContentRepository`.

---

## 5. Android Starter File Structure & Toolchain
- **AGP:** 8.7.3
- **Kotlin:** 2.0.21
- **Compose BOM:** 2024.12.01 (Material 3, `activity-compose:1.9.3`)
- **compileSdk / targetSdk:** 35, **minSdk:** 24, **Java:** 17
- **Base Infrastructure Files:**
  - `build.gradle.kts` (root build script)
  - `settings.gradle.kts`
  - `gradle.properties`
  - `gradle/wrapper/gradle-wrapper.properties` (Gradle 8.11.1)
  - `app/build.gradle.kts`
  - `app/src/main/AndroidManifest.xml`
- **Application Source Files:**
  - `app/src/main/java/{packagePath}/MainActivity.kt`

---

## 6. Build-Worker Compatibility Verification
Inspection of `cloud-build-worker/src/materializer.py` lines 62–82 confirms:
- Any file path starting with `app/` is written directly into `workspace_dir/app/...`.
- If any `.kt` or `.java` file is uploaded by the client, `has_kotlin_source` is flagged `True`.
- When `has_kotlin_source == True`, the fallback `DefaultMainActivity.kt` is **not written**.
- **Conclusion:** The AL-11 build worker fully supports multi-file and custom Kotlin packages without requiring any worker changes or special cases.

---

## 7. Proposed Minimal Integration Points
1. **Enum (`android_starter_template.dart`)**:
   Defines `counter`, `memo`, `penny`, `progress`, and `goodHours`.
2. **UI (`projects_view.dart`)**:
   Adds a conditional `DropdownButtonFormField<AndroidStarterTemplate>` to the dialog when `selectedType == ProjectType.android`. Counter Demo remains the default.
3. **Dispatcher (`android_template_generator.dart`)**:
   Receives selected template and project name, delegates to `AndroidTemplateConfig` for Counter (byte-identical), or invokes template-specific Kotlin builders while sharing base Gradle/Manifest configuration.

---

## 8. Protected Files & Components
- `WebTemplate` and Web generation flow (`apps/nomad_mobile/lib/data/templates/web_template.dart`).
- `AndroidTemplateConfig` default counter logic (`apps/nomad_mobile/lib/data/templates/android_template_config.dart`).
- All build providers (`CloudBuildApiClient`, `CloudBuildProvider`, `BuildOrchestrator`).
- Cloud build worker scripts and tests (`cloud-build-worker/src/*`).
- Git release tag `v-AL-11.0`.

---

## 9. Baseline Test Verification
- Mobile app unit/widget tests: **323 passed** (0 failed).
- Worker unit tests: **12 passed** (0 failed).
- Baseline health is 100% operational.
