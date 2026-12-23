# AL-13 Defect & Quality Register

This document registers all defects, regressions, and quality anomalies discovered and resolved during Milestone AL-13.
For full Root Cause Analysis, failed attempts, and technical rationale, see [`AL13_INCIDENT_RCA_LEDGER.md`](./AL13_INCIDENT_RCA_LEDGER.md).

---

## Summary Matrix

| Defect ID | Component | Severity | Status | RCA Ledger Link |
| :--- | :--- | :--- | :--- | :--- |
| `DEF-AL13-001` | AppIdentitySection (UI) | Minor | Resolved | [View RCA in Ledger](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-001-flutter-framework-assertion-on-switchlisttile-missing-material-ancestor) |
| `DEF-AL13-002` | AppIdentitySection (Sync State) | Moderate | Resolved | [View RCA in Ledger](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-002-race-condition-between-widget-controller-listener-and-textformfieldonchanged-in-test-harness) |
| `DEF-AL13-003` | ArtifactManager (Path Validation) | Moderate | Resolved | [View RCA in Ledger](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-003-premature-normalization-in-artifactmanagerstoreartifact-bypassing-traversal-checks) |
| `DEF-AL13-004` | AppIdentitySettings (Model) | Minor | Resolved | [View RCA in Ledger](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-004-missing-convenience-property-escapedxmldisplayname-on-appidentitysettings) |
| `DEF-AL13-005` | AndroidBuildService Mocks (Test Suite) | Minor | Resolved | [View RCA in Ledger](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-005-test-mock-fakeandroidbuildservicebuild-method-signature-mismatch) |

---

## Detailed Defect Entries

### `DEF-AL13-001`: Missing Material ancestor assertion in AppIdentitySection
* **Component:** `apps/nomad_mobile/lib/ui/android/app_identity_section.dart`
* **Severity:** Minor
* **Status:** Resolved
* **Description:** `SwitchListTile` inside a decorated `Container` threw a Flutter framework assertion (`debugCheckHasMaterial`) when pumped in widget tests.
* **Resolution:** Wrapped `SwitchListTile` with `Material(type: MaterialType.transparency, child: ...)`.
* **RCA & Attempts:** See [`AL13_INCIDENT_RCA_LEDGER.md`](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-001-flutter-framework-assertion-on-switchlisttile-missing-material-ancestor).
* **Verification:** `test/ui/android/app_identity_section_test.dart` passes.

---

### `DEF-AL13-002`: Widget test programmatic text entry did not disengage display/APK sync
* **Component:** `apps/nomad_mobile/lib/ui/android/app_identity_section.dart`
* **Severity:** Moderate
* **Status:** Resolved
* **Description:** `tester.enterText()` directly mutated `TextEditingController.value`, firing listeners before `TextFormField.onChanged`, causing `_isSynced` to remain `true` during persistence.
* **Resolution:** Added `_isProgrammaticUpdate` flag and direct controller listeners to immediately disengage `_isSynced` on manual text entry.
* **RCA & Attempts:** See [`AL13_INCIDENT_RCA_LEDGER.md`](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-002-race-condition-between-widget-controller-listener-and-textformfieldonchanged-in-test-harness).
* **Verification:** `test/ui/android/app_identity_section_test.dart` passes.

---

### `DEF-AL13-003`: ArtifactManager.storeArtifact stripped path traversal before validating customFileName
* **Component:** `apps/nomad_mobile/lib/android_build/artifact_manager.dart`
* **Severity:** Moderate
* **Status:** Resolved
* **Description:** `p.basename(customFileName)` was executed before inspecting the path for traversal components (`..`, `/`, `\`), stripping path components before validation could reject them.
* **Resolution:** Directly inspect `customFileName.trim()` for illegal path separators and verify `p.basename(trimmed) == trimmed` prior to file operations.
* **RCA & Attempts:** See [`AL13_INCIDENT_RCA_LEDGER.md`](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-003-premature-normalization-in-artifactmanagerstoreartifact-bypassing-traversal-checks).
* **Verification:** `test/android_build/artifact_manager_custom_name_test.dart` passes.

---

### `DEF-AL13-004`: Missing convenience property escapedXmlDisplayName on AppIdentitySettings
* **Component:** `apps/nomad_mobile/lib/android_build/app_identity_settings.dart`
* **Severity:** Minor
* **Status:** Resolved
* **Description:** Static XML escaping method `escapeForManifestXml` was present on `AppIdentitySettings` but the instance getter was absent, causing compile errors in build providers during pipeline integration.
* **Resolution:** Added `String get escapedXmlDisplayName => escapeForManifestXml(displayName);` to `AppIdentitySettings`.
* **RCA & Attempts:** See [`AL13_INCIDENT_RCA_LEDGER.md`](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-004-missing-convenience-property-escapedxmldisplayname-on-appidentitysettings).
* **Verification:** `test/android_build/app_identity_pipeline_test.dart` passes.

---

### `DEF-AL13-005`: Test mock FakeAndroidBuildService.build method signature mismatch
* **Component:** `test/android_build/android_build_controller_test.dart`, `test/ui/android/build_diagnostics_sheet_test.dart`
* **Severity:** Minor
* **Status:** Resolved
* **Description:** Adding `AppIdentitySettings? identitySettings` to `AndroidBuildService.build()` caused test mock subclasses (`FakeAndroidBuildService`, `FakeSuccessBuildService`) to fail Dart method override covariance rules.
* **Resolution:** Updated mock signatures to accept `{AppIdentitySettings? identitySettings, Duration? timeout}`.
* **RCA & Attempts:** See [`AL13_INCIDENT_RCA_LEDGER.md`](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-005-test-mock-fakeandroidbuildservicebuild-method-signature-mismatch).
* **Verification:** `flutter analyze` and `flutter test` pass with 0 warnings.