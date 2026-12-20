# AL-10 Implementation Plan: Mobile Artifact Delivery & Installation

**Sprint:** AL-10 — Complete Mobile Artifact Delivery & Installation
**Baseline Release:** v-AL-9 (\12d7be1\)
**Target:** Complete user-facing Android APK export, install, share, inspect, and history management.
**Date:** 2026-12-21
**Status:** APPROVED with corrections (see §10 Reviewer Amendments)

---

## 1. Architectural Strategy & Boundary Assessment

### 1.1 Zero-Third-Party Native Integration
Per §4.3 and §8.3 of the brief, we avoid introducing unnecessary third-party Flutter packages.
Instead, we implement a lightweight, purpose-built native Android bridge via **Flutter MethodChannel** directly inside \pps/nomad_mobile/android\:
- AndroidX \FileProvider\ for scoped content URI generation.
- Android Storage Access Framework (SAF \ACTION_CREATE_DOCUMENT\) for permission-less APK exports.
- Android \ACTION_VIEW\ intent with \FLAG_GRANT_READ_URI_PERMISSION\ for native installation.
- Unknown-app install permission check via \packageManager.canRequestPackageInstalls()\.
- Native Android Share Sheet via \Intent.ACTION_SEND\ wrapped in \Intent.createChooser\.

### 1.2 Preserved Core Contracts (DO NOT MODIFY)
- \BuildOrchestrator\: Provider routing and probe guarantees.
- \CloudBuildProvider\ & \CloudBuildApiClient\: Remote pipeline contracts.
- \CompanionBuildProvider\ & \LocalHostBuildProvider\: All provider implementations.
- \ADBService\: Remains intact as active option in diagnostics.
- \ArtifactManager\: Extended minimally and only where existing APIs are insufficient.
- Existing artifact SHA-256 verification pipeline in \CloudBuildProvider._downloadVerifyAndStoreArtifact()\.
- Existing 3-artifact retention policy.

### 1.3 ADR Decision
**No new ADR required at planning stage.** The implementation is an internal mobile-platform extension.
**Conditional:** If the audit reveals a material change to artifact ownership, persistence, or cross-platform contracts, STOP and propose an ADR before implementation.

---

## 2. Critical Implementation Constraints (Reviewer Mandates)

### 2.1 FileProvider — Verify Before Use (§Reviewer-A)
Do NOT assume AndroidX FileProvider is immediately usable. The developer MUST verify:
- [ ] AndroidX Core dependency is available in the Gradle dependency tree.
- [ ] No conflicting provider declarations exist from Flutter plugins.
- [ ] Manifest merge behavior does not override or duplicate the provider.
- [ ] Provider authority \com.nomadlab.nomad_mobile.fileprovider\ is unique and matches exactly between manifest and Kotlin code.
- [ ] \es/xml/nomad_file_paths.xml\ is correctly configured and referenced.

### 2.2 SAF Export — Activity Lifecycle (§Reviewer-B)
\ACTION_CREATE_DOCUMENT\ is asynchronous. The native implementation MUST handle:
- [ ] Activity result delivery via \ActivityResultLauncher\ (not deprecated \onActivityResult\).
- [ ] User cancellation (return null/empty result, preserve source).
- [ ] Activity recreation or interruption (process death survival).
- [ ] Destination URI availability and writability.
- [ ] Stream creation failures with proper cleanup.
- [ ] Partial writes (delete incomplete destination file on failure).
- [ ] Closing streams reliably in all code paths (try-finally or use{}).
- [ ] **Bounded-buffer streaming.** Do NOT load the entire APK into memory. Use 8KB–64KB chunks.
- [ ] SAF is the PRIMARY export mechanism. No broad storage permissions.

### 2.3 FileProvider Path Security (§Reviewer-C)
Before creating any content URI, the native bridge MUST:
- [ ] Resolve the canonical file path (\File.getCanonicalPath()\).
- [ ] Confirm the path belongs to the permitted Nomad artifact directory (\
omad_builds/\).
- [ ] Confirm it is a regular, existing file (not a symlink, directory, or missing).
- [ ] Confirm the file is eligible for the requested operation (verified, non-zero size).
- [ ] **Reject any path outside the artifact directory.** This prevents arbitrary private file exposure.

### 2.4 Installation Outcome Accuracy (§Reviewer-D)
- [ ] The native bridge reports ONLY what it actually knows.
- [ ] Do NOT infer successful installation from an activity result code.
- [ ] Distinguish clearly between: intent launched, user cancelled, installer error, unknown outcome.
- [ ] Account for Android version differences in installer behavior (Android 10+ vs older).
- [ ] Never mark an artifact as "installed" merely because the installer intent was launched.

### 2.5 ArtifactManager Extensions — Investigate First (§Reviewer-E)
Before implementing \deleteArtifact()\ or \erifyArtifactSha256()\:
- [ ] Inspect whether equivalent operations already exist in the codebase.
- [ ] Deletion MUST be scoped to the project's artifact directory.
- [ ] Deletion MUST NOT accept an arbitrary filesystem path without validating ownership.
- [ ] Do NOT duplicate SHA-256 verification if the existing pipeline provides a reusable function.
- [ ] Check \CloudBuildProvider._downloadVerifyAndStoreArtifact()\ for extractable verification logic.

### 2.6 Build History — Investigate Before Building (§Reviewer-F)
This is the largest unresolved architectural question. Before building any history UI:
- [ ] Determine whether artifact metadata is persisted beyond the filesystem.
- [ ] Determine whether historical build IDs and timestamps are recoverable from \ApkArtifact\.
- [ ] Determine whether metadata survives application restart (it does: filesystem-based).
- [ ] Determine how missing files are reconciled (file deleted externally).
- [ ] Determine whether local, companion, and cloud builds expose compatible artifact information.
- [ ] **Do NOT introduce a separate database until this investigation is complete.**
- [ ] Current \ApkArtifact\ metadata: \projectId\, \ilePath\, \yteSize\, \modifiedAt\, \ileName\.
- [ ] Build ID is NOT currently stored in \ApkArtifact\. Evaluate whether filename parsing or a new field is needed.

---

## 3. Additional Acceptance Criteria (Reviewer Additions)

| Scenario | Required Behavior |
|---|---|
| User cancels export | No success state; source artifact remains intact |
| Export destination already exists | Handle filename conflict safely (SAF handles this natively) |
| App closes during export | No misleading completed export; partial file cleaned up |
| Artifact deleted externally | History identifies it as unavailable; no crash |
| APK modified after verification | Re-verification prevents unsafe delivery |
| Two actions target same APK | Avoid conflicting file operations (sequential locking) |
| User denies installation permission | Explain how to enable it; link to settings |
| User cancels native installer | Artifact remains available; no state corruption |
| FileProvider receives invalid path | Reject the request; log diagnostic; no crash |
| Sharing with no compatible app | Show user-friendly message; no crash |
| Storage full during export | Report error; clean up partial file |
| Artifact corrupted on disk | Detect and report; do not deliver |

---

## 4. Workstream Breakdown & Sequence

\\\
AL10.1 (Platform + Export) ──► AL10.2 (Install) ──► AL10.3 (Share) ──► AL10.4 (UI & History) ──► AL10.5 (Verification)
\\\

### AL10.1 — Android Platform Foundation & Export
1. Verify FileProvider availability (§2.1 checklist).
2. Configure \AndroidManifest.xml\: FileProvider declaration, \REQUEST_INSTALL_PACKAGES\.
3. Create \es/xml/nomad_file_paths.xml\ with scoped \<cache-path>\.
4. Register MethodChannel \com.nomadlab.nomad_mobile/artifact_delivery\ in \MainActivity.kt\.
5. Implement SAF export: \exportArtifact(sourcePath, suggestedName)\ with bounded-buffer streaming.
6. Implement path security validation (§2.3 checklist).
7. Create Dart-side \ArtifactDeliveryService\ with platform channel bridge.
8. Handle activity lifecycle correctly (§2.2 checklist).
9. Unit tests with mock method channel; integration test on physical device.

### AL10.2 — Native Installation
1. Implement \canRequestPackageInstalls()\ native method.
2. Implement \openInstallPermissionSettings()\ native method.
3. Implement \installPackage(filePath)\ with content URI and \FLAG_GRANT_READ_URI_PERMISSION\.
4. Handle installation outcome accurately (§2.4 checklist).
5. Dart-side permission flow with user guidance.
6. Preserve existing ADB installation path in \BuildDiagnosticsSheet\.
7. Tests covering permission denied, cancelled, and success scenarios.

### AL10.3 — Native Sharing
1. Implement \shareArtifact(filePath, title)\ with content URI.
2. Configure \Intent.ACTION_SEND\ with \pplication/vnd.android.package-archive\ MIME.
3. Grant temporary read URI permission.
4. Handle missing share targets gracefully.
5. Ensure source artifact remains intact after sharing.
6. Tests for share sheet invocation and error cases.

### AL10.4 — Artifact Management UI & History
1. Investigate build history capabilities (§2.6 checklist) BEFORE building UI.
2. Extend \ArtifactManager\ minimally (§2.5 checklist):
   - \deleteArtifact(EntityId projectId, String filePath)\ with path ownership validation.
   - Only if needed: reusable SHA-256 verification function.
3. Create \BuildHistorySheet\ or integrate into workspace:
   - List stored builds (timestamp, size, filename, verification status).
   - Action controls: Install, Export, Share, Delete.
   - Confirmation dialog for deletion.
   - Handle missing/unavailable artifacts gracefully.
4. Add native Install/Export/Share buttons to \BuildDiagnosticsSheet\.
5. Widget tests for all states (loading, empty, error, populated).

### AL10.5 — Verification, Regression & Release
1. Full regression suite execution (all 66 existing tests + new tests).
2. Physical-device validation on Samsung Galaxy Tab S8 + phone.
3. Test with REAL APK artifacts, not mocked files.
4. Verify all §3 acceptance criteria scenarios.
5. Update documentation: \AL10_ANDROID_ARTIFACT_INTEGRATION.md\, \AL10_TEST_REPORT.md\, \REPO_INDEX.md\.
6. Complete \SPRINT_COMPLETION_REPORT.md\ and \AL10_DEFECT_REGISTER.md\.

---

## 5. Final Architectural Decisions (Locked)

### Preserve (DO NOT MODIFY)
- BuildOrchestrator and provider routing.
- CloudBuildProvider and CloudBuildApiClient contracts.
- ADBService.
- Existing artifact verification and retention behavior.
- All three build providers (cloud, companion, local-host).

### Extend (Minimal, scoped changes only)
- Android platform integration (MethodChannel, FileProvider, intents).
- ArtifactManager ONLY where existing APIs are demonstrably insufficient.
- User-facing artifact management UI.
- BuildDiagnosticsSheet (add native action buttons alongside ADB).

### Do NOT Introduce
- Third-party packages without written justification and security assessment.
- A parallel artifact database without architectural approval.
- Broad Android storage permissions (\READ_EXTERNAL_STORAGE\, \WRITE_EXTERNAL_STORAGE\).
- Unnecessary cloud infrastructure changes.
- Automatic provider fallback changes.

---

## 6. Testing Requirements Summary

- **Unit tests:** ArtifactDeliveryService (mock channel), ArtifactManager extensions, metadata correctness.
- **Platform integration tests:** FileProvider URI generation, SAF export, install intent, share intent.
- **Widget tests:** BuildHistorySheet, updated BuildDiagnosticsSheet.
- **Regression:** All 66 existing tests must continue passing.
- **Physical device:** Samsung Galaxy Tab S8 (AL-9 device) + Android phone. REAL APKs only.
