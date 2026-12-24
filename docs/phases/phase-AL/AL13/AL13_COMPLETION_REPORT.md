# AL-13 Completion Report: Build Experience & App Identity

**Status: Not ready for release tag**

## Delivered
* Per-project app display name and APK filename, with sync, validation and persistence (schema v3).
* Manifest label patched on the build copy; application IDs unchanged.
* Manual build environment selection with a saved global preference and no fallback to another provider.
* Fix for targeted provider probing (`DEF-AL13-006`).

## Starter Templates (unit level only)
| Template | Manifest patch (simulated) | Unique applicationId | Real APK build |
| :--- | :--- | :--- | :--- |
| Counter Demo | Pass | Pass | Not verified |
| Memo | Pass | Pass | Not verified |
| Penny | Pass | Pass | Not verified |
| Progress | Pass | Pass | Not verified |
| GoodHours | Pass | Pass | Not verified |

## Environments (real end-to-end build)
| Environment | Priority | Status |
| :--- | :--- | :--- |
| Codespaces / Cloud Builder | P0 | Not verified |
| Windows host | P2 | Not verified |
| Termux companion | P3 | Not verified |

## Open Items Before Tagging
1. Real Codespaces build: check app label, APK filename and SHA-256.
2. Check the `workspace_view.dart` build path honors identity and environment.
3. Add a test for the diagnostics sheet availability probe.

## Related Documents
`AL13_BASELINE_AUDIT_REPORT.md`, `AL13_DEFECT_REGISTER.md`, `AL13_INCIDENT_RCA_LEDGER.md`, ADR-0012