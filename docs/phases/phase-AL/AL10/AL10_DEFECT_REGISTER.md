# AL10 Defect Register

## Scope

This register records defects and verification gaps found during AL-10 implementation and automated testing. A passing automated test suite does not replace validation of Android system UI flows on a physical device.

## Resolved Defects

| ID | Severity | Finding | Resolution | Status |
|---|---|---|---|---|
| AL10-TST-01 | Medium | The build-history widget test timed out in `pumpAndSettle()` while artifact loading performed real `dart:io` operations and an indeterminate progress indicator remained active. | Updated the test to allow real-I/O event-loop progress and pump Flutter frames explicitly. The delete flow now awaits the artifact-list reload before the test checks the empty state. | Resolved; `build_history_sheet_test.dart` passes. |
| AL10-TST-02 | Medium | An attempted wholesale rewrite of the build-history widget test used delivery-service types and constructor parameters that do not exist in this repository. | Restored the existing test/API shape and limited the correction to test pumping and cleanup. | Resolved; test compiles and passes. |
| AL10-ANL-01 | Low | `flutter analyze` identified an unused import and several `prefer_const_constructors` findings in the touched service and provider test files. | Removed the unused imports and applied the missing `const` constructors. | Resolved; `flutter analyze` reports no issues. |
| AL10-PS-01 | Medium | Earlier PowerShell double-quoted here-strings expanded Dart/Kotlin interpolation expressions while generating source files. | Corrected the affected source surgically and adopted single-quoted PowerShell here-strings for generated code and documentation. | Resolved; current Dart analysis and automated tests pass. |

## Open Verification Items

| ID | Priority | Item | Required Verification | Status |
|---|---|---|---|---|
| AL10-DEV-01 | High | SAF export, including destination selection, cancellation, and large-file streaming, has not been confirmed on a physical Android device. | Export a representative APK on-device; verify the selected destination and file contents, confirm cancellation handling, and exercise a large artifact without excessive memory use. | Open — device validation not recorded. |
| AL10-DEV-02 | High | Install permission settings navigation and the Android package installer handoff have not been confirmed on a physical device. | Test both permission states, verify settings navigation, and confirm the app reports that the installer was launched without claiming installation completed. | Open — device validation not recorded. |
| AL10-DEV-03 | Medium | Native APK sharing and recipient handling have not been confirmed on a physical Android device. | Open the system share sheet, verify the APK attachment and read permission, and test cancellation or dismissal behavior. | Open — device validation not recorded. |

## Summary

No unresolved Dart analyzer findings or automated-test failures are known from the recorded AL-10 verification. The three Android device-validation items above remain open; they must not be represented as passed until device results are recorded.
