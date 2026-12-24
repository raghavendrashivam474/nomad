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
| `DEF-AL13-006` | BuildOrchestrator (Provider Probing) | Moderate | Resolved | [View RCA in Ledger](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-006-premature-abort-in-buildorchestrator-when-preceding-provider-probe-throws) |
| `DEF-AL13-007` | BuildDiagnosticsSheet (Compilation) | Minor | Resolved | [View RCA in Ledger](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-007-missing-provider-contract-imports-in-builddiagnosticssheet) |
| `DEF-AL13-008` | Template Compatibility Test | Minor | Resolved | [View RCA in Ledger](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-008-starter-template-test-assumed-legacy-manifest-package-attribute) |
| `DEF-AL13-009` | BuildDiagnosticsSheet (Availability Probe) | Major | Fix applied | See RCA Ledger |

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
### `DEF-AL13-006`: Premature abort in BuildOrchestrator when preceding provider probe throws
* **Component:** `apps/nomad_mobile/lib/android_build/providers/build_orchestrator.dart`
* **Severity:** Moderate
* **Status:** Resolved
* **Description:** In `BuildOrchestrator.selectOptimalProvider([targetType])`, if an earlier registered provider threw an exception or timed out during probing, the `catch` block prematurely returned `UnavailableFallbackProvider` without evaluating remaining candidates matching `targetType`.
* **Resolution:** In `selectOptimalProvider`, record probe error capabilities without early-returning unless the matching target is found or all registered providers are exhausted.
* **RCA & Attempts:** See [`AL13_INCIDENT_RCA_LEDGER.md`](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-006-premature-abort-in-buildorchestrator-when-preceding-provider-probe-throws).
* **Verification:** `test/android_build/providers/build_orchestrator_test.dart` passes.
---

### `DEF-AL13-008`: Starter template test assumed legacy manifest package attribute
* **Component:** `apps/nomad_mobile/test/data/templates/al13_starter_template_compatibility_test.dart`
* **Severity:** Minor
* **Status:** Resolved
* **Description:** The starter template compatibility test attempted to assert package namespace isolation by parsing `package="..."` from `AndroidManifest.xml`. Modern Android Gradle Plugin 8.x templates define `namespace` and `applicationId` inside `app/build.gradle.kts` and omit the deprecated manifest package attribute, causing the test assertion to fail with a null match.
* **Resolution:** Updated the test assertion to extract `applicationId` and `namespace` directly from `app/build.gradle.kts`, verifying distinct application IDs across all 5 starter templates (`com.nomad.lab`, `com.nomad.memo`, `com.nomad.penny`, `com.nomad.progress`, `com.nomad.goodhours`).
* **RCA & Attempts:** See [`AL13_INCIDENT_RCA_LEDGER.md`](./AL13_INCIDENT_RCA_LEDGER.md#def-al13-008-starter-template-test-assumed-legacy-manifest-package-attribute).
* **Verification:** `test/data/templates/al13_starter_template_compatibility_test.dart` passes all 6 tests.

---

### `DEF-AL13-007`: Missing provider contract imports in BuildDiagnosticsSheet
* **Component:** `apps/nomad_mobile/lib/ui/android/build_diagnostics_sheet.dart`
* **Severity:** Minor
* **Status:** Resolved
* **Resolution:** Added imports for `build_provider.dart` and `build_orchestrator.dart`.
* **RCA & Attempts:** See `AL13_INCIDENT_RCA_LEDGER.md`, `DEF-AL13-007`.

---

### `DEF-AL13-009`: Availability probe could report false availability
* **Component:** `apps/nomad_mobile/lib/ui/android/build_diagnostics_sheet.dart`
* **Severity:** Major
* **Status:** Fix applied; dedicated test pending
* **Resolution:** Report unavailable unless a matching provider answers; probe providers independently with a timeout.