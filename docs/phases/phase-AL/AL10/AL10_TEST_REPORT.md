# AL10 Automated & Manual Test Report

## 1. Executive Summary
Sprint AL-10 implemented Android mobile artifact delivery (SAF export, native install via FileProvider, native share sheet, build history & artifact lifecycle management). All automated unit, widget, and integration tests across both packages pass with zero analyzer issues.

- **`packages/nomad_core` Test Suite:** 20 / 20 passing (100%)
- **`apps/nomad_mobile` Test Suite:** 316 / 316 passing (100%)
- **Dart Analyzer (`flutter analyze`):** 0 errors, 0 warnings, 0 infos (Clean)
- **Physical Device Validation:** Marked as **Pending On-Device Verification** (see Section 4).

## 2. Test Execution Matrix

| Test Suite | Scope | Target Capabilities | Result |
| :--- | :--- | :--- | :---: |
| `artifact_delivery_service_test.dart` | Unit (Mock MethodChannel) | - Export artifact success, cancel, error<br>- Install APK success (`installerLaunched`), permission required, error<br>- Share APK success, cancel, error<br>- Unknown install source permissions check & settings launch | **10 / 10 PASS** |
| `artifact_manager_test.dart` | Unit | - Store artifact (retention policy limit of 3)<br>- `deleteArtifact` valid project path<br>- `deleteArtifact` rejection of path outside project dir | **PASS** |
| `build_history_sheet_test.dart` | Widget / UI | - Render empty state when no builds exist<br>- Render list with "LATEST" badge and metadata<br>- Tap Install -> triggers delivery service<br>- Tap Export -> triggers delivery service<br>- Tap Share -> triggers delivery service<br>- Tap Delete -> shows confirmation dialog -> confirms -> artifact removed and empty state shown | **2 / 2 PASS** |
| `build_diagnostics_sheet_test.dart` | Widget / UI | - Verifies header renders `open_build_history_button`<br>- Verifies build outcome diagnostics & ADB device controls | **PASS** |
| `workspace_android_build_test.dart` | Widget / Integration | - Existing Android build flow still passes after header wiring (no new assertion yet for `build_history_button`) | **PASS** |
| `nomad_core` Test Suite | Domain / Models | - Core entity IDs, workspace, and content repository tests | **20 / 20 PASS** |
| Complete `nomad_mobile` Suite | App Regression | - All providers, orchestrators, live activity, panels, and UI tests | **316 / 316 PASS** |

## 3. Security & Validation Verification

| Security Rule | Verification Mechanism | Result |
| :--- | :--- | :---: |
| **Path Traversal Protection (Dart)** | `ArtifactManager.deleteArtifact` checks `p.isWithin(projectDirPath, filePath)` | PASS |
| **Path Traversal Protection (Kotlin)** | `MainActivity.kt` canonical path checks against `cacheDir/nomad_builds` | NOT AUTOMATED (code inspection only; no Kotlin test exists) |
| **FileProvider Scope** | XML paths definition strictly maps `<cache-path name="nomad_builds" path="nomad_builds/" />` | PASS (Static Config) |
| **Honest Outcome Reporting** | Service returns `installerLaunched` vs `permissionRequired` without falsely asserting installation completed | PASS (Unit) |
| **Bounded Streaming Memory** | Streaming copy to SAF destination; buffer size and heap behavior not verified by test or formal review | UNVERIFIED (requires device check AL10-DEV-01) |

## 4. Physical Android Hardware Verification Status

| Manual Check ID | Flow | Environment | Status |
| :--- | :--- | :--- | :--- |
| `AL10-DEV-01` | SAF Document Creation & Export | Android 13/14 Physical Device | PENDING HARDWARE TEST |
| `AL10-DEV-02` | Unknown Source Permission & Installer Handoff | Android 13/14 Physical Device | PENDING HARDWARE TEST |
| `AL10-DEV-03` | OS Share Sheet & Chooser Handoff | Android 13/14 Physical Device | PENDING HARDWARE TEST |

*Note: Automated tests verify the platform channel contract, method call arguments, and error states. Physical device execution of the Android OS System UI dialogs remains to be confirmed on hardware during deployment testing.*

