# Workstream D: Dependency Audit

**Milestone:** NEQ-01
**Generated:** 2026-12-29 22:36:28 UTC

---

## 1. Executive Summary
Workstream D reviewed declared dependencies across `apps/nomad_mobile/pubspec.yaml` and `packages/nomad_core/pubspec.yaml`.
- **Total Declared Direct Third-Party Packages:** 10
- **Directly Imported Packages:** 10
- **Unreferenced / Transitive Candidates:** 0

---

## 2. Dependency Usage Matrix (apps/nomad_mobile)

| Package | Status |
|---|---|
| `archive` | Active |
| `sqflite` | Active |
| `path` | Active |
| `path_provider` | Active |
| `uuid` | Active |
| `webview_flutter` | Active |
| `sqflite_common_ffi_web` | Active |
| `sqflite_common_ffi` | Active |
| `crypto` | Active |
| `flutter_secure_storage` | Active |

### Potentially Unused / Implicitly Used Packages
- All declared direct packages have direct import references.

---

## 3. Findings Register (Workstream D)

### Finding DP-001: Declared Packages Lacking Direct Dart Imports
- **Component:** `apps/nomad_mobile`
- **Exact Location:** `apps/nomad_mobile/pubspec.yaml`
- **Observation:** Certain packages are declared in `pubspec.yaml` dependencies but show zero static Dart import statements in `lib/`.
- **Evidence:** All declared direct packages have direct import references.
- **Existing Purpose:** Some packages may be native-only plugins (e.g., Android background service or platform integration), or were added during earlier milestones and subsequently superseded.
- **Impact Area:** Dependency Bloat, Build Time, APK Footprint.
- **Severity:** Medium
- **Confidence:** Needs Further Investigation (Platform check required before removal)
- **Recommended Direction:** In NEQ-02, verify whether each flagged package provides native Android Gradle plugins or assets before authorizing removal.
- **Risks and Dependencies:** Removing a package that injects Android native activities, manifest entries, or Gradle dependencies would break runtime native behavior.
- **Verification Method:** Perform clean APK build with candidate removed; run full integration test suite on device/emulator.

### Finding DP-002: Loose Version Pinning in Core Packages
- **Component:** `packages/nomad_core` / `apps/nomad_mobile`
- **Exact Location:** `pubspec.yaml`
- **Observation:** Mix of caret constraints and loose version specifications across dependencies.
- **Evidence:** Standard caret dependencies permit automatic minor/patch version upgrades during `pub get`, which can introduce silent breaking changes across environments.
- **Existing Purpose:** Standard Dart package defaults.
- **Impact Area:** Reproducibility, Build Reliability.
- **Severity:** Low
- **Confidence:** Confirmed
- **Recommended Direction:** Ensure `pubspec.lock` is committed and tracked in version control, and pin mission-critical crypto/security dependencies strictly.
- **Risks and Dependencies:** Low.
- **Verification Method:** Lockfile consistency checks across clean environments.

---
*End of Workstream D Audit.*