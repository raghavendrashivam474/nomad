# Sprint AL-10.2 — Baseline Audit & Root Cause Analysis

## 1. Executive Summary & Verification Context

- **Baseline Tag**: `v-AL-10.1`
- **Baseline Commit**: `0d4a8a9`
- **Feature Branch**: `fix/AL10.2-android-starter-reliability`
- **Sprint Goal**: Resolve native Android starter launch failure, establish a reliable interactive starter (counter/interaction), provide distinct application display name customization, and preserve existing build/artifact delivery capabilities.

---

## 2. Existing Architecture & Generation Flow

### 2.1 Project Generation Path
1. **Creation**: Triggered via `projects_view.dart` (`_createProject` / `_createAndroidProjectFiles`).
2. **Template Source**:
   - `AndroidTemplate` (`apps/nomad_mobile/lib/data/templates/android_template.dart`) defines a static in-memory map of starter files for Kotlin + Jetpack Compose (AGP 8.7.3, Kotlin 2.0.21, Compose BOM 2024.12.01).
   - `AndroidTemplateConfig` (`apps/nomad_mobile/lib/data/templates/android_template_config.dart`) provides a customizable starter with an interactive counter component, but `projects_view.dart` was bypassing it and referencing static `AndroidTemplate.files` directly.
3. **Storage**: Project nodes and file contents are written into SQLite via `WorkspaceRepository` and `FileContentRepository`.

### 2.2 Cloud Build Transmission & Materialization
1. **Snapshotting**: `CloudBuildProvider._snapshotProjectFiles()` walks the project SQLite file nodes and produces a `Map<String, String>` where keys are relative paths from project root (e.g., `app/src/main/java/com/nomad/lab/MainActivity.kt`, `app/build.gradle.kts`, `app/src/main/AndroidManifest.xml`).
2. **API Payload**: `CloudBuildSubmissionRequest` sends `projectName`, `packageName`, and the `files` map to `POST /api/v1/builds`.
3. **Worker Materialization**: `cloud-build-worker/src/materializer.py` materializes the project into an isolated scratch directory.

---

## 3. Identified Root Causes

### 3.1 Primary Launch Crash: Path Nesting Bug in Worker Materializer
- **Defect Location**: `cloud-build-worker/src/materializer.py` (lines 78–86)
- **Observed Code**:
  ```python
  for rel_path, content in user_files.items():
      clean_path = safe_relpath(rel_path)
      target_path = os.path.join(workspace_dir, "app", "src", "main", clean_path)

```

* **Mechanism of Failure**:
* The client transmits workspace files with paths relative to the project root: `app/src/main/java/com/nomad/lab/MainActivity.kt`.
* The worker prepends `"app"`, `"src"`, `"main"` to `clean_path`, writing the source file to:
`workspace_dir/app/src/main/app/src/main/java/com/nomad/lab/MainActivity.kt`.
* Gradle compiles the project with source directory `app/src/main/java`. Because that folder is completely empty, Gradle compiles 0 classes in that package.
* Furthermore, `has_kotlin_source` is set to `True` because `clean_path.endswith(".kt")`, so the fallback `DefaultMainActivity.kt` is also skipped.


* **Runtime Result**: The APK builds successfully (an empty APK shell), but upon launch Android aborts with:
`android.content.ActivityNotFoundException: Unable to find explicit activity class {com.nomad.lab/com.nomad.lab.MainActivity}` or `ClassNotFoundException`.

### 3.2 Display Name Reverting to Raw Identifier

* **Defect Location**: `apps/nomad_mobile/lib/android_build/providers/cloud_build_provider.dart` (lines 88–91)
* **Observed Code**:
```dart
String _resolveProjectName(EntityId projectId) {
  final sanitized = projectId.value.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  return sanitized.isNotEmpty ? sanitized : 'NomadApp';
}

```


* **Mechanism of Failure**:
* `projectId.value` (a raw UUID or millisecond timestamp) was passed as `projectName` in the build submission.
* The worker substituted `__PROJECT_NAME__` in `AndroidManifest.xml` (`android:label="__PROJECT_NAME__"`) and `strings.xml` with that raw ID.
* When installed on a device, the Android OS reads `android:label` and displays `app-debug-1797870224744505` or the raw UUID instead of the human-readable project or app name.



### 3.3 Package Name Resolution Regex Incompatibility

* **Defect Location**: `cloud_build_provider.dart` (lines 75–85)
* **Mechanism of Failure**:
* Resolves package name via regex `package\s*=\s*"([^"]+)"` in `AndroidManifest.xml`.
* Modern AGP 8+ templates declare the package name in `app/build.gradle.kts` (`namespace = "..."` / `applicationId = "..."`), leaving `package=` omitted from the manifest root.
* As a result, `_resolvePackageName` always fell back to `com.nomad.app`, causing package/activity mismatches if the user customized their package.



---

## 4. Protected Components & Boundaries

The following components remain explicitly protected:

* **Cloud Build API**: No endpoint or contract breakage; retains `POST`/`GET` semantics.
* **Worker Pipeline**: No change to worker execution model or toolchain; only fix workspace materialization paths.
* **ArtifactManager**: Preserves storage directory, SHA-256 verification, and retention pruning contracts.
* **Native Delivery Bridge**: Preserves SAF export, native package installer `Intent`, and share sheet bridge.

---

## 5. Implementation Plan

### Workstream A — Starter Reliability & Worker Fix

* Fix `cloud-build-worker/src/materializer.py` to correctly map root-relative files (e.g., if path starts with `app/` or root files like `settings.gradle.kts`, do not prefix with `app/src/main/`).
* Wire `projects_view.dart` to use `AndroidTemplateConfig` so newly created projects immediately receive the interactive counter starter.
* Verify unit tests for materializer.

### Workstream B — Installed Application Identity Customization

* Add display name resolution: pass the human-readable project/app name (from `Project` entity or explicit configuration) instead of `projectId.value`.
* Ensure `app_name` string resource / manifest label reflects the user's chosen display name.
* Ensure APK export filename remains independently customizable (via SAF export dialog) without altering internal app metadata.

### Workstream C — Verification & Hardening

* Run worker unit tests.
* Run mobile unit tests (`nomad_mobile`, `nomad_core`).
* Validate full project materialization and compilation.
* Physical device installation and launch verification.