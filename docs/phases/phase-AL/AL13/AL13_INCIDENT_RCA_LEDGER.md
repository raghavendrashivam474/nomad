# AL-13 Incident Root Cause Analysis (RCA) & Attempt Ledger

This document maintains an in-depth relational record of every defect, diagnostic attempt, failed hypothesis, and final resolution during Milestone AL-13.
It is linked via foreign key (`DEF_ID`) to [`AL13_DEFECT_REGISTER.md`](./AL13_DEFECT_REGISTER.md).

---

## Schema Relationship

```text
+------------------------------------+          +-----------------------------------------+
|      AL13_DEFECT_REGISTER.md       |          |       AL13_INCIDENT_RCA_LEDGER.md       |
+------------------------------------+          +-----------------------------------------+
| PK: DEF_ID                         |<=== FK ==| FK: DEF_ID                              |
|     Title                          |          |     Symptom & Failure Mode              |
|     Component                      |          |     Attempted Approaches (Tries)        |
|     Severity & Status              |          |     Why Initial Tries Failed (RCA)      |
|     Summary Resolution             |          |     Final Validated Solution            |
|     Verification Command           |          |     Technical Architectural Rationale   |
+------------------------------------+          +-----------------------------------------+

```

---

## Incident Records

### [DEF-AL13-001] Flutter Framework Assertion on SwitchListTile Missing Material Ancestor

* **Foreign Key (`DEF_ID`):** `DEF-AL13-001`
* **Target Component:** `apps/nomad_mobile/lib/ui/android/app_identity_section.dart`
* **Failure Mode / Symptom:** Executing `flutter test test/ui/android/app_identity_section_test.dart` threw a Flutter framework runtime assertion:
`'package:flutter/src/material/list_tile.dart': Failed assertion: line 1234: 'debugCheckHasMaterial(context)'.`
* **Attempt History:**
1. **Attempt 1 (Failed):** Directly placed `SwitchListTile` inside a decorated `Container(decoration: BoxDecoration(color: ...))` inside the `Card`.
* *Why it failed:* `ListTile` and `SwitchListTile` expect an enclosing `Material` widget ancestor in the element tree to render ink splashes and manage transparent highlight layers. While `Card` provides `Material`, custom container wrappers can break material query context in isolated widget test harnesses.


2. **Attempt 2 (Worked):** Wrapped `SwitchListTile` in `Material(type: MaterialType.transparency, child: SwitchListTile(...))`.
* *Why it works:* Explicitly introduces a zero-cost transparent `Material` ancestor right above the tile, satisfying `debugCheckHasMaterial` without altering visual styles or layout constraints.




* **Architectural Rationale:** Preserves clean UI hierarchy and allows the widget to be rendered in isolation or nested inside arbitrary sheets (`BuildDiagnosticsSheet`, modal sheets, or settings panels).
* **Verification:** `test/ui/android/app_identity_section_test.dart` passes with full widget pump.

---

### [DEF-AL13-002] Race Condition Between Widget Controller Listener and TextFormField.onChanged in Test Harness

* **Foreign Key (`DEF_ID`):** `DEF-AL13-002`
* **Target Component:** `apps/nomad_mobile/lib/ui/android/app_identity_section.dart`
* **Failure Mode / Symptom:** When `tester.enterText(apkField, 'CustomApk.apk')` was called, the test expected `isSynced` to become `false`. Instead, `isSynced` remained `true` and the APK filename was immediately overwritten back to the display name.
* **Attempt History:**
1. **Attempt 1 (Failed):** Relied solely on `TextFormField.onChanged` to disengage `_isSynced = false`.
* *Why it failed:* Flutter's `WidgetTester.enterText()` directly mutates `TextEditingController.value`. This fires the display name controller's listener before or concurrently with `onChanged`, causing the sync listener to re-evaluate while `_isSynced` was still `true`.


2. **Attempt 2 (Failed):** Added debounce timer to listener.
* *Why it failed:* In widget test environment (`pumpAndSettle`), fake async timers complicate widget tests and do not deterministically guarantee listener order.


3. **Attempt 3 (Worked):** Added explicit programmatic update guard flag (`_isProgrammaticUpdate`) and attached direct listeners to `_apkController.addListener()` to synchronously unset `_isSynced` whenever the user or tester types in the APK filename box.
* *Why it works:* Immediate synchronous flag mutation ensures that whether the change originates from `onChanged` or controller value assignment, `_isSynced` is cleared prior to any persistence callback.




* **Architectural Rationale:** Prevents unintentional display-name-to-APK-filename sync loops while preserving immediate reactivity.
* **Verification:** `test/ui/android/app_identity_section_test.dart` verified:
* Display name typing updates APK name when synced.
* APK name editing disables sync.
* Re-enabling sync resets APK filename to normalized display name.



---

### [DEF-AL13-003] Premature Normalization in ArtifactManager.storeArtifact Bypassing Traversal Checks

* **Foreign Key (`DEF_ID`):** `DEF-AL13-003`
* **Target Component:** `apps/nomad_mobile/lib/android_build/artifact_manager.dart`
* **Failure Mode / Symptom:** `expect(() => manager.storeArtifact(..., customFileName: '../escape.apk'), throwsArgumentError)` returned a successful `ApkArtifact` instead of throwing `ArgumentError`.
* **Attempt History:**
1. **Attempt 1 (Failed):** `final sanitized = p.basename(customFileName.trim());` followed by `if (sanitized.contains('..')) throw ArgumentError(...).`
* *Why it failed:* `p.basename('../escape.apk')` strips the directory path down to `'escape.apk'`. Therefore, `sanitized` no longer contains `'..'` or `'/'`, effectively neutralizing the safety check.


2. **Attempt 2 (Worked):**
* Restored baseline `ArtifactManager` structure and inline models.
* Validated raw input: `if (trimmed.contains('/') || trimmed.contains(r'\') || trimmed.contains('..') || p.basename(trimmed) != trimmed) throw ArgumentError(...).`
* Checked file extension: `if (!trimmed.toLowerCase().endsWith('.apk')) throw ArgumentError(...).`
* Added timestamp-based collision archiving for existing files (`MyApk-1710000000.apk`) to preserve build history retention.
* *Why it works:* The raw un-sanitized string is inspected before any filesystem path operations. If any path separator or relative traversal token is present, it is rejected immediately with `ArgumentError`.




* **Architectural Rationale:** Protects host filesystem integrity on all build targets (Windows host, Termux Android, and remote Linux container) while ensuring clean build history rotation.
* **Verification:** `test/android_build/artifact_manager_test.dart` (7 tests) and `test/android_build/artifact_manager_custom_name_test.dart` (3 tests) all pass.

---

### [DEF-AL13-004] Missing Convenience Property escapedXmlDisplayName on AppIdentitySettings

* **Foreign Key (`DEF_ID`):** `DEF-AL13-004`
* **Target Component:** `apps/nomad_mobile/lib/android_build/app_identity_settings.dart`
* **Failure Mode / Symptom:** Compilation failure during pipeline integration: `The getter 'escapedXmlDisplayName' isn't defined for the type 'AppIdentitySettings'.`
* **Attempt History:**
1. **Attempt 1 (Failed):** Called `identitySettings.escapedXmlDisplayName` directly on instances in `CloudBuildProvider` and `AndroidBuildService` assuming property existed.
* *Why it failed:* The model originally only declared static `escapeForManifestXml(String text)` method without an instance getter.


2. **Attempt 2 (Worked):** Added `String get escapedXmlDisplayName => escapeForManifestXml(displayName);` to `AppIdentitySettings`.
* *Why it works:* Provides a direct, clean accessor for pipeline consumers without requiring them to repeatedly call static functions with `displayName`.




* **Architectural Rationale:** Enforces encapsulation so that consumers of `AppIdentitySettings` do not need manual string transformation logic.
* **Verification:** `test/android_build/app_identity_pipeline_test.dart` passes.

---

### [DEF-AL13-005] Test Mock FakeAndroidBuildService.build Method Signature Mismatch

* **Foreign Key (`DEF_ID`):** `DEF-AL13-005`
* **Target Component:** `test/android_build/android_build_controller_test.dart`, `test/ui/android/build_diagnostics_sheet_test.dart`
* **Failure Mode / Symptom:** Dart analysis error: `'FakeAndroidBuildService.build' isn't a valid override of 'AndroidBuildService.build'.`
* **Attempt History:**
1. **Attempt 1 (Failed):** Updated `AndroidBuildService.build(EntityId, {AppIdentitySettings? identitySettings})` without updating test fakes.
* *Why it failed:* Subclasses overriding a method with optional named parameters must accept superclass optional parameters to maintain covariance/contravariance rules.


2. **Attempt 2 (Worked):** Updated `FakeAndroidBuildService.build` and `FakeSuccessBuildService.build` signatures to accept `{AppIdentitySettings? identitySettings, Duration? timeout}`.
* *Why it works:* Restores strict Dart type compliance across production interfaces and test mock implementations.




* **Architectural Rationale:** Guarantees test fakes conform faithfully to the production service contract.
* **Verification:** `flutter analyze` and `flutter test` pass with zero analyzer errors.
---

### [DEF-AL13-006] Premature Abort in BuildOrchestrator When Preceding Provider Probe Throws
* **Foreign Key (`DEF_ID`):** `DEF-AL13-006`
* **Target Component:** `apps/nomad_mobile/lib/android_build/providers/build_orchestrator.dart`
* **Failure Mode / Symptom:** When an explicit target (e.g. `BuildProviderType.remoteRunner`) was requested in an orchestrator configured with `[CompanionBuildProvider, CloudBuildProvider]`, a failure probing companion (e.g. companion daemon offline causing `SocketException`) caused `selectOptimalProvider` to immediately return `UnavailableFallbackProvider` claiming the cloud target was unavailable without ever checking the cloud provider.
* **Attempt History:**
  1. **Attempt 1 (Failed):** Caught error and checked `if (targetType != null) return UnavailableFallbackProvider(...)`.
     * *Why it failed:* Assumed any exception during provider iteration belonged to the targeted provider, ignoring multi-provider topologies where earlier providers might fail before the target is evaluated.
  2. **Attempt 2 (Worked):** Added caught probe errors to `probed` capabilities accumulator, continued iterating, and only returned `UnavailableFallbackProvider` if the specific targeted provider was evaluated and confirmed unavailable or if all providers were exhausted without a match.
     * *Why it works:* Isolates provider probe failures from one another, ensuring targeted requests reach their intended provider deterministically while maintaining zero silent fallback.
* **Architectural Rationale:** Preserves strict non-fallback isolation while allowing robust multi-provider configurations where individual backends may be offline.
* **Verification:** `test/android_build/providers/build_orchestrator_test.dart` verified targeted provider selection with throwing companion provider.
---

### [DEF-AL13-007] Missing Provider Contract Imports in BuildDiagnosticsSheet
* **Foreign Key (`DEF_ID`):** `DEF-AL13-007`
* **Target Component:** `apps/nomad_mobile/lib/ui/android/build_diagnostics_sheet.dart`
* **Failure Mode / Symptom:** Dart compiler failed when building `test/ui/android/build_diagnostics_sheet_test.dart`:
  * `'BuildOrchestrator' isn't a type.`
  * `The method 'BuildCapabilities' isn't defined for the type '_BuildDiagnosticsSheetState'.`
  * `The getter 'BuildProviderType' isn't defined.`
* **Attempt History:**
  1. **Attempt 1 (Failed):** Injected `BuildEnvironmentSelector` probe callback referencing `BuildOrchestrator` and `BuildProviderType` into `build_diagnostics_sheet.dart` without verifying that those symbols were imported.
     * *Why it failed:* `build_diagnostics_sheet.dart` previously only imported `android_build/build_result.dart` and `cloud_build_api_client.dart`; it never directly referenced the orchestrator or provider enum contracts.
  2. **Attempt 2 (Worked):** Added explicit imports for `../../android_build/providers/build_provider.dart` and `../../android_build/providers/build_orchestrator.dart`.
     * *Why it works:* Satisfies compiler symbol resolution across all embedded provider probe invocations.
* **Architectural Rationale:** Ensures self-contained compilation of diagnostics sheet UI components while directly interrogating the active orchestrator.
* **Verification:** `flutter analyze` and `test/ui/android/build_diagnostics_sheet_test.dart` both passed with 0 errors.
---

### [DEF-AL13-008] Starter Template Test Assumed Legacy Manifest Package Attribute
* **Foreign Key (`DEF_ID`):** `DEF-AL13-008`
* **Target Component:** `apps/nomad_mobile/test/data/templates/al13_starter_template_compatibility_test.dart`
* **Failure Mode / Symptom:** Test failure in `al13_starter_template_compatibility_test.dart`:
  `Expected: not null, Actual: <null>` when evaluating `RegExp(r'package="([^"]+)"').firstMatch(manifest)`.
* **Attempt History:**
  1. **Attempt 1 (Failed):** Queried generated `AndroidManifest.xml` for `package="..."` attribute to verify non-conflicting package IDs across all 5 templates.
     * *Why it failed:* Nomad templates migrated to AGP 8.7.3 in AL-12, which deprecates the `package` attribute in `AndroidManifest.xml` in favor of declarative `namespace` and `applicationId` DSL properties in `app/build.gradle.kts`.
  2. **Attempt 2 (Worked):** Adjusted regex parser to inspect `app/build.gradle.kts` for `applicationId = "..."` and `namespace = "..."`.
     * *Why it works:* Correctly verifies modern AGP 8 DSL configuration and ensures all 5 templates maintain strictly isolated unique application IDs.
* **Architectural Rationale:** Conforms test verifications to modern Android build conventions without polluting starter template manifests with deprecated attributes.
* **Verification:** `test/data/templates/al13_starter_template_compatibility_test.dart` verified all 5 starter templates produce unique application IDs.

---

### [DEF-AL13-009] Availability Probe Could Report False Availability
* **Foreign Key (`DEF_ID`):** `DEF-AL13-009`
* **Symptom (found by code review):** Cloud and Workstation defaulted to available when no provider matched; one throwing provider aborted the whole probe.
* **Attempt 1 (Failed):** Sequential probe with a hardcoded availability fallback.
* **Attempt 2 (Applied):** Independent probes with timeouts; no match means unavailable.