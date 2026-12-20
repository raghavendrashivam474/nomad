# AL-10 Implementation Plan: Mobile Artifact Delivery & Installation

**Sprint:** AL-10 — Complete Mobile Artifact Delivery & Installation  
**Baseline Release:** v-AL-9 (\12d7be1\)  
**Target:** Complete user-facing Android APK export, install, share, inspect, and history management.  
**Date:** 2026-12-21  

---

## 1. Architectural Strategy & Boundary Assessment

### 1.1 Zero-Third-Party Native Integration
Per §4.3 and §8.3 of the brief, we avoid introducing unnecessary third-party Flutter packages (such as \open_file\, \share_plus\, or generic file-picker plugins).
Instead, we implement a lightweight, purpose-built native Android bridge via **Flutter MethodChannel** directly inside \pps/nomad_mobile/android\:
- Standard AndroidX \FileProvider\ (already available in Flutter Android runtime).
- Android Storage Access Framework (SAF \ACTION_CREATE_DOCUMENT\) or \MediaStore.Downloads\ for clean, permission-less APK exports.
- Android \PackageInstaller\ / \ACTION_VIEW\ intent with \FLAG_GRANT_READ_URI_PERMISSION\.
- Unknown-app install permission check via \packageManager.canRequestPackageInstalls()\ and intent to \Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES\.
- Native Android Share Sheet via \Intent.ACTION_SEND\ wrapped in \Intent.createChooser\.

### 1.2 Preserved Core Contracts
The following components remain strictly protected:
- \BuildOrchestrator\: Provider routing and probe guarantees remain untouched.
- \CloudBuildProvider\ & \CloudBuildApiClient\: Remote pipeline contracts unchanged.
- \ADBService\: Remains intact as an active option in diagnostics for desktop-connected testing.
- \ArtifactManager\: Extended minimally (e.g. single-artifact deletion and SHA-256 verification), preserving the 3-artifact retention policy and directory conventions.

### 1.3 ADR Check
Does this sprint require a new ADR?
- **No.** The implementation extends \pps/nomad_mobile\ via a platform channel (\com.nomadlab.nomad_mobile/artifact_delivery\) and adds UI sheets without altering system boundaries, data persistence structures, or cross-package contracts. Per §9 of the brief, extension without material design change does not require an ADR.

---

## 2. Workstream Breakdown & Sequence

\\\
AL10.1 (Export) ──► AL10.2 (Install) ──► AL10.3 (Share) ──► AL10.4 (UI & History) ──► AL10.5 (Verification)
\\\

### Workstream 1: Android Platform Layer & SAF Export (AL10.1)
1. **Manifest & FileProvider:**
   - Configure \ndroidx.core.content.FileProvider\ in \AndroidManifest.xml\.
   - Add \REQUEST_INSTALL_PACKAGES\ permission.
   - Create \es/xml/nomad_file_paths.xml\ exposing \<cache-path path="nomad_builds/" />\.
2. **Native Kotlin Channel:**
   - Register \com.nomadlab.nomad_mobile/artifact_delivery\ in \MainActivity.kt\.
   - Implement \exportArtifact(sourcePath, fileName)\:
     - Uses SAF \Intent.ACTION_CREATE_DOCUMENT\ with MIME \pplication/vnd.android.package-archive\.
     - Streams bytes directly to user-chosen destination using bounded buffer chunks (avoiding OOM on large APKs).
3. **Dart Service Bridge:**
   - Create \ArtifactDeliveryService\ with interface and Android platform channel implementation.
   - Add unit tests with mock binary streams.

### Workstream 2: Native Android APK Installation (AL10.2)
1. **Permission Check & Navigation:**
   - Native method \canRequestPackageInstalls()\ returning boolean.
   - Native method \openInstallPermissionSettings()\.
2. **Install Intent:**
   - Native method \installPackage(filePath)\:
     - Converts filesystem path to \content://com.nomadlab.nomad_mobile.fileprovider/...\ URI.
     - Launches \Intent.ACTION_VIEW\ or \PackageInstaller\ with \FLAG_GRANT_READ_URI_PERMISSION\.
     - Distinguishes between *launched intent* vs *installation outcome* (honoring §3 AL10-02).
3. **Dart Bridge & State Handling:**
   - Graceful error mapping for denied permissions, missing files, or activity cancellations.

### Workstream 3: Native APK Sharing (AL10.3)
1. **Share Intent:**
   - Native method \shareArtifact(filePath, title)\:
     - Resolves content URI via \FileProvider\.
     - Configures \Intent.ACTION_SEND\ with MIME \pplication/vnd.android.package-archive\.
     - Grants temporary read URI permission.
     - Wraps in \Intent.createChooser\.
2. **Dart Bridge:**
   - Safety checks confirming file existence and non-zero byte size before launching share sheet.

### Workstream 4: Build History & Artifact Management UI (AL10.4)
1. **ArtifactManager Extensions:**
   - Add \deleteArtifact(EntityId projectId, String filePath)\ to safely delete an individual APK without purging other builds.
   - Add \erifyArtifactSha256(String filePath, String expectedSha)\.
2. **UI: Build History & Artifact Management:**
   - Create \BuildHistorySheet\ (or integrate into workspace):
     - Lists all stored builds for the active project (timestamp, size, filename).
     - Individual action controls: **Install**, **Export**, **Share**, **Delete**.
     - Confirmation dialog for destructive deletion.
     - Real-time refresh when build completes or artifact is removed.
3. **Diagnostics Integration:**
   - Add on-device native Install/Export/Share buttons directly on \BuildDiagnosticsSheet\ alongside existing ADB options.

### Workstream 5: Reliability, Regression & Release Verification (AL10.5)
1. **Automated Tests:**
   - Unit tests for \ArtifactDeliveryService\ (mock method channel).
   - Unit tests for \ArtifactManager.deleteArtifact\.
   - Widget tests for \BuildHistorySheet\ and updated \BuildDiagnosticsSheet\.
   - Full regression suite execution.
2. **Documentation & Release Deliverables:**
   - Update \AL10_ANDROID_ARTIFACT_INTEGRATION.md\.
   - Complete \AL10_TEST_REPORT.md\ and \AL10_DEFECT_REGISTER.md\.
   - Update living \REPO_INDEX.md\.
   - Complete \SPRINT_COMPLETION_REPORT.md\.
