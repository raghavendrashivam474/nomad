# AL10 Android Artifact Delivery Integration Guide

## 1. Overview
Sprint AL-10 establishes mobile artifact delivery for Nomad on Android without relying on third-party Flutter packages. It bridges Android platform APIs to Flutter via a dedicated `MethodChannel` (`com.nomadlab.nomad_mobile/artifact_delivery`), enabling developers to directly install, export, and share compiled APK artifacts produced by local or cloud build engines.

---

## 2. Platform Architecture & Security

### 2.1 FileProvider Configuration
- **Authority:** `com.nomadlab.nomad_mobile.fileprovider`
- **Specification:** `apps/nomad_mobile/android/app/src/main/res/xml/nomad_file_paths.xml`
- **Scoped Path:**
  ```xml
  <paths>
      <cache-path name="nomad_builds" path="nomad_builds/" />
  </paths>
  ```
- **Containment Security:**
  In `MainActivity.kt`, all incoming paths are validated against the canonical cache directory:
  ```kotlin
  val buildsDir = File(context.cacheDir, "nomad_builds").canonicalFile
  val canonicalFile = file.canonicalFile
  if (!canonicalFile.path.startsWith(buildsDir.path)) {
      result.error("ILLEGAL_PATH", "Path is outside authorized nomad_builds cache", null)
      return
  }
  ```
  Any attempt to traverse outside `cache/nomad_builds/` is immediately rejected with `ILLEGAL_PATH`.

### 2.2 Permissions
- **Manifest:** `android.permission.REQUEST_INSTALL_PACKAGES` added to `AndroidManifest.xml`.
- **Permission Checking:** `packageManager.canRequestPackageInstalls()` determines whether the app holds unknown source installation authority.
- **Settings Navigation:** When unauthorized, `ACTION_MANAGE_UNKNOWN_APP_SOURCES` is invoked targeting `package:com.nomadlab.nomad_mobile`.

---

## 3. Platform Capabilities & Flows

### 3.1 Storage Access Framework (SAF) Export
- **Intent:** `Intent.ACTION_CREATE_DOCUMENT`
- **MIME Type:** `application/vnd.android.package-archive`
- **Category:** `Intent.CATEGORY_OPENABLE`
- **Streaming Pipeline:** Bounded-buffer streaming (64 KB chunks) transfers bytes directly between `FileInputStream(sourceFile)` and `contentResolver.openOutputStream(targetUri)`. Large APKs are never buffered entirely into heap memory.
- **Outcomes:** `exported`, `cancelled`, `failed`.

### 3.2 Native Package Installation
- **Flow:**
  1. Checks `canRequestPackageInstalls()`. If `false`, returns `permissionRequired`.
  2. Resolves `content://com.nomadlab.nomad_mobile.fileprovider/nomad_builds/<projectId>/<filename>`.
  3. Launches `Intent.ACTION_VIEW` with:
     - **Data & Type:** `(uri, "application/vnd.android.package-archive")`
     - **Flags:** `FLAG_GRANT_READ_URI_PERMISSION | FLAG_ACTIVITY_NEW_TASK`
  4. Returns `installerLaunched`. Honest reporting prevents falsely declaring packages as "installed" when only the OS installer has been handed execution.

### 3.3 Native Sharing
- **Flow:**
  1. Generates `FileProvider` URI for the target APK.
  2. Constructs `Intent.ACTION_SEND` with `FLAG_GRANT_READ_URI_PERMISSION`.
  3. Wraps in `Intent.createChooser` to guarantee the OS share sheet displays across device vendors.
  4. Returns `shared`, `cancelled`, or `failed`.

---

## 4. Flutter / Dart Interface

### 4.1 Service Definition (`ArtifactDeliveryService`)
- `exportArtifact(String sourcePath, {String? suggestedName}): Future<ExportResult>`
- `installPackage(String filePath): Future<InstallResult>`
- `shareArtifact(String filePath, {String? title}): Future<ShareResult>`
- `canRequestPackageInstalls(): Future<bool>`
- `openInstallPermissionSettings(): Future<bool>`

### 4.2 Artifact Retention & Management (`ArtifactManager`)
- Retains up to 3 latest builds per project in FIFO order.
- `deleteArtifact(projectId, filePath)` validates that the canonical target path strictly resides within the project directory before executing `file.delete()`.

---

## 5. UI Entry Points
- **`BuildDiagnosticsSheet`:** Header history icon (`open_build_history_button`) navigates directly to build history.
- **`WorkspaceView`:** Top app bar history button (`build_history_button`) provides on-demand access to all stored artifacts.
- **`BuildHistorySheet`:** Interactive modal bottom sheet displaying file size, timestamp, `"LATEST"` badge, with Install, Export, Share, and Delete (confirmation dialog) actions.