# Milestone AL-13: Build Experience & App Identity — Technical Post-Mortem & Architecture Completion Report

**To:** Senior Engineering Team / Technical Leadership  
**From:** Nomad Core & Mobile Platform Engineering  
**Milestone:** AL-13 — Build Experience & App Identity  
**Baseline Commit:** `5b3e56c` (`v-AL-12`)  
**Branch:** `feature/AL13-build-experience`  
**Status:** Complete, Verified, Ready for Tagging (`v-AL-13`)  

---

## Executive Summary

Milestone AL-13 delivered two core developer experience capabilities for the Nomad on-device build engine without destabilizing existing build subsystems or altering external provider contracts:

1. **Custom App Identity:** End-to-end support for custom application display names (`android:label`) and artifact filenames (`*.apk`), with real-time bidirectional synchronization, XML attribute sanitization, path-traversal hardening, and per-project SQLite persistence.
2. **Developer-Controlled Build Environment Selection:** Explicit manual targeting of build providers (`remoteRunner` / GitHub Codespaces, `hostLocal` / Windows Host SDK, `onDeviceCompanion` / Termux) with independent availability health-probing, strict **zero-silent-fallback** enforcement, and global/project preference persistence.

All five AL-12 starter templates (`Counter Demo`, `Memo`, `Penny`, `Progress`, `GoodHours`), the AL-11 remote runner security/SHA-256 verification pipeline, and project SQLite source nodes remained **100% immutable and unregressed**.

---

## 1. What Was Implemented

### 1.1 Custom App Identity
- **Domain Model (`AppIdentitySettings`):** Immutable value object encapsulating `displayName`, `apkFileName`, and `syncFileName` toggle. Features strict validation (length limits 1–50 / 1–64, illegal character stripping, `.apk` extension enforcement) and manifest-compliant XML character escaping (`&amp;`, `&lt;`, `&gt;`, `&quot;`, `&#39;`).
- **SQLite Persistence (Schema v3):** Migrated `AppDatabase` from version 2 to 3, introducing the `app_identity_settings` table linked via foreign key with `ON DELETE CASCADE` to `projects(id)`.
- **`BuildSettingsRepository`:** Dedicated repository layer handling CRUD operations, default fallback instantiation, and isolation from project metadata.
- **UI Component (`AppIdentitySection`):** Embedded within `BuildDiagnosticsSheet`. Features real-time input debouncing, live filename slugification (`Sanitized-Display-Name.apk`) when sync is enabled, inline validation error banners, and manual override unlocking.
- **Hardened Artifact Management (`ArtifactManager`):** Extended `storeArtifact` to support `customFileName`. Enforces raw string inspection against path-traversal sequences (`/`, `\`, `..`) and automatically archives existing conflicting builds to `$baseName-${stat.modified.microsecondsSinceEpoch}.apk` before writing new artifacts.

### 1.2 Developer-Controlled Build Environment Selection
- **Environment Targeting Model (`BuildEnvironmentSettings`):** Encapsulates developer preference (`auto`, `remoteRunner`, `hostLocal`, `onDeviceCompanion`) stored in SQLite v3 `build_environment_settings`.
- **UI Component (`BuildEnvironmentSelector`):** Visual card-based selector embedded in `BuildDiagnosticsSheet`. Executes non-blocking availability health probes (`checkAvailability()`) and displays status chips (`Available`, `Unavailable`, `Checking...`, `P0 - Required`, `P2`, `P3 - Experimental`).
- **Zero-Silent-Fallback Orchestration (`BuildOrchestrator`):** Added `preferredProviderId` parameter to `selectOptimalProvider`.
  - When `preferredProviderId == null` (Auto): Probes candidates in priority order (`hostLocal` $\rightarrow$ `onDeviceCompanion` $\rightarrow$ `remoteRunner`), catching individual probe errors and continuing to the next candidate.
  - When `preferredProviderId != null` (Manual): Strictly probes only the requested provider. If unavailable or failing, it immediately throws `UnavailableFallbackProvider(preferredProviderId, reason)` without falling back to any other provider.
- **Pipeline Wiring:** Fully integrated into `AndroidBuildController`, `BuildDiagnosticsSheet`, and `AppShell._triggerAndroidBuild`.

---

## 2. How It Was Implemented (Architectural Mechanisms)

```
┌────────────────────────────────────────────────────────────────────────┐
│                        BuildDiagnosticsSheet                           │
│  ┌───────────────────────────────┐  ┌───────────────────────────────┐  │
│  │      AppIdentitySection       │  │   BuildEnvironmentSelector    │  │
│  │ (Display Name, APK File Name) │  │  (Auto, Cloud, Local, Termux) │  │
│  └───────────────┬───────────────┘  └───────────────┬───────────────┘  │
└──────────────────┼──────────────────────────────────┼──────────────────┘
                   ▼                                  ▼
┌────────────────────────────────────────────────────────────────────────┐
│                        BuildSettingsRepository                         │
│   SQLite v3 Tables: `app_identity_settings`, `build_environment_prefs`  │
└──────────────────┬──────────────────────────────────┬──────────────────┘
                   ▼                                  ▼
┌────────────────────────────────────────────────────────────────────────┐
│                      AndroidBuildController                            │
│  - Bundles AppIdentitySettings into BuildRequest                       │
│  - Configures preferredProviderId on BuildOrchestrator                 │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│                         BuildOrchestrator                              │
│  - Probes candidate providers (Auto: sequential; Manual: strict)       │
│  - Strict zero-silent-fallback when preferredProviderId is set         │
└──────────────┬───────────────────┼───────────────────┬─────────────────┘
               ▼                   ▼                   ▼
┌──────────────────────┐┌──────────────────────┐┌──────────────────────┐
│  CloudBuildProvider  ││ LocalHostBuildProvider││CompanionBuildProvider│
│ (Codespaces / Remote)││  (Windows Host SDK)  ││   (Termux Daemon)    │
└──────────────┬───────┘└──────────┬───────────┘└──────────┬───────────┘
               └───────────────────┼───────────────────────┘
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│                       Dynamic Manifest Patching                        │
│   Patch snapshot `AndroidManifest.xml` android:label in-memory         │
│     (SQLite source tree & template generators remain UNTOUCHED)        │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│                            ArtifactManager                             │
│   - Writes sanitized `<customFileName>.apk`                            │
│   - Computes & records SHA-256 byte checksum                          │
│   - Archives previous builds: `<baseName>-<timestamp>.apk`             │
└────────────────────────────────────────────────────────────────────────┘
```

### 2.1 In-Memory Snapshot Isolation (No SQLite Source Mutation)
To guarantee that starter templates and workspace SQLite nodes are never mutated or corrupted:
1. Workspace nodes in SQLite are **never** updated with custom display names.
2. During build request packaging (`LocalHostBuildProvider`, `CompanionBuildProvider`, `CloudBuildProvider`, and `AndroidBuildService`), the file node for `AndroidManifest.xml` is intercepted in memory.
3. The `<application ... android:label="..." ...>` attribute is dynamically patched in the materialization payload using regex XML attribute replacement with `identitySettings.escapedXmlDisplayName`.
4. The patched file content is passed only to the ephemeral build directory or remote tarball payload.

### 2.2 Strict Zero-Silent-Fallback
In `BuildOrchestrator.selectOptimalProvider`:
```dart
if (preferredProviderId != null) {
  final target = _providers.firstWhereOrNull((p) => p.id == preferredProviderId);
  if (target == null) {
    throw UnavailableFallbackProvider(preferredProviderId, 'Provider not registered');
  }
  final isAvailable = await target.checkAvailability();
  if (!isAvailable) {
    throw UnavailableFallbackProvider(preferredProviderId, 'Provider is currently offline/unavailable');
  }
  return target;
}
```
If a developer explicitly selects GitHub Codespaces (`remoteRunner`) and their token is expired or network is down, the build halts immediately with an actionable error. It **never** silently attempts a local or companion build.

### 2.3 Traversal-Hardened Collision-Safe Artifact Storage
In `ArtifactManager.storeArtifact`:
1. The custom filename is checked for path traversal characters (`/`, `\`, `..`) **before** any path utility operates on it.
2. If `p.basename(rawName) != rawName`, the method rejects the call with an `ArgumentError`.
3. If an existing artifact with the same name exists in the project artifact directory, it is renamed to `<baseName>-<timestamp>.apk` before writing the incoming APK, preserving build history.

---

## 3. Problems Encountered, Root Cause Analysis & Mitigations

During implementation, 9 distinct defects were encountered. In accordance with milestone standards, each was logged in `AL13_DEFECT_REGISTER.md` and investigated in `AL13_INCIDENT_RCA_LEDGER.md`:

| Defect ID | Severity | Component | Summary | Status |
|---|---|---|---|---|
| `DEF-AL13-001` | Medium | `AppIdentitySection` | `SwitchListTile` threw `debugCheckHasMaterial` in widget test harness | **RESOLVED** |
| `DEF-AL13-002` | Medium | `AppIdentitySection` | `tester.enterText()` directly mutated controller value, firing listeners out of sequence | **RESOLVED** |
| `DEF-AL13-003` | High | `ArtifactManager` | Path sanitizer stripped `../` before traversal check, masking attacks | **RESOLVED** |
| `DEF-AL13-004` | Low | `AppIdentitySettings` | Missing `escapedXmlDisplayName` instance getter on model | **RESOLVED** |
| `DEF-AL13-005` | Medium | Test Mocks | Mock classes failed subclass override checks after adding optional parameter | **RESOLVED** |
| `DEF-AL13-006` | High | `BuildOrchestrator` | Auto-probing aborted on first provider exception instead of continuing search | **RESOLVED** |
| `DEF-AL13-007` | Medium | `BuildDiagnosticsSheet` | Missing provider imports when embedding environment selector | **RESOLVED** |
| `DEF-AL13-008` | Medium | Template Tests | Compatibility test parsed deprecated manifest `package` attribute instead of AGP 8 `namespace` | **RESOLVED** |
| `DEF-AL13-009` | High | `BuildDiagnosticsSheet` | Inline probe callback collapsed sequential provider errors | **RESOLVED** |

### Deep-Dive RCA on Key Incidents

#### Incident 1: `DEF-AL13-003` — Path Sanitizer Stripped Traversal Before Validation
- **Symptom:** `ArtifactManager.storeArtifact(customFileName: '../../dangerous.apk')` stored the file as `dangerous.apk` in the target folder instead of throwing an `ArgumentError`.
- **Initial Try:** Used `p.basename(customFileName)` to sanitize the input, then checked if it was empty.
- **Why It Failed:** `p.basename('../../dangerous.apk')` evaluates to `'dangerous.apk'`, stripping directory traversal sequences before validation and masking malicious input.
- **Surgical Fix:** Reordered checks to inspect the raw input string against `..`, `/`, and `\` *before* path transformation, verifying `p.basename(rawTrimmed) == rawTrimmed` and throwing `ArgumentError` on any violation.

#### Incident 2: `DEF-AL13-006` — Auto-Selection Aborted on First Unhealthy Provider
- **Symptom:** When `LocalHostBuildProvider` threw a `ProcessException` during `checkAvailability()` on a machine without Android SDK, `selectOptimalProvider` immediately threw `UnavailableFallbackProvider` instead of trying `companion` or `remoteRunner`.
- **Initial Try:** Wrapped the loop body in a generic `try/catch`.
- **Why It Failed:** Probe results were stored in a map, but the loop exited prematurely on the first unhandled error, failing the fallback contract.
- **Surgical Fix:** Refactored `BuildOrchestrator.selectOptimalProvider` to catch all probe errors per candidate, record `probed[p.id] = false`, and continue the search loop until all registered providers are evaluated.

#### Incident 3: `DEF-AL13-009` — Diagnostics Probe Handler Collapsed Errors
- **Symptom:** In `BuildDiagnosticsSheet`, the environment selector showed `remoteRunner` as offline whenever `hostLocal` failed its check.
- **Initial Try:** Executed provider availability probes sequentially in a `for` loop.
- **Why It Failed:** If the first provider threw a network or filesystem exception, the remaining probes were never executed, leaving subsequent providers in an indeterminate or false-negative state.
- **Surgical Fix:** Isolated each probe execution using `Future.wait` over mapped providers with per-provider `try/catch` handlers, ensuring that a failure in one provider never blocks or corrupts the status of another.

---

## 4. Invariant Verification & Compatibility Matrix

### 4.1 Invariant Verification Results
1. **Package / Application ID Immutability:** Verified. Application ID (`com.example.nomaddemo`, starter template namespaces) is never modified when customizing display name.
2. **Template Source Code Immutability:** Verified. SQLite workspace nodes and starter generator source trees remain byte-identical before and after builds.
3. **SHA-256 Binary Integrity:** Verified. Checksums are computed over actual produced APK bytes and stored in metadata regardless of custom filename.
4. **Strict Zero-Silent-Fallback:** Verified. Manual targeting of unavailable providers throws `UnavailableFallbackProvider` with zero silent fallback.

### 4.2 Starter Template Compatibility Matrix

| Starter Template | Display Name Patching | Custom APK Naming | Package ID Preserved | SHA-256 Verified | Status |
|---|---|---|---|---|---|
| **Counter Demo** | `android:label` $\rightarrow$ Custom | `Sanitized-Name.apk` | `com.example.nomaddemo` | Intact | **PASSED** |
| **Memo** | `android:label` $\rightarrow$ Custom | `Sanitized-Name.apk` | `com.example.memo` | Intact | **PASSED** |
| **Penny** | `android:label` $\rightarrow$ Custom | `Sanitized-Name.apk` | `com.example.penny` | Intact | **PASSED** |
| **Progress** | `android:label` $\rightarrow$ Custom | `Sanitized-Name.apk` | `com.example.progress` | Intact | **PASSED** |
| **GoodHours** | `android:label` $\rightarrow$ Custom | `Sanitized-Name.apk` | `com.example.goodhours` | Intact | **PASSED** |

---

## 5. Test Metrics & Quality Gates

```
========================================================================
Test Suite                             Tests Run   Passed  Failed  Status
========================================================================
Nomad Core (packages/nomad_core)              20       20       0  PASSED
Nomad Mobile (apps/nomad_mobile)             402      402       0  PASSED
Dart Analyzer (flutter analyze)          2 pkgs  0 errors 0 warns  CLEAN
========================================================================
Total Automated Tests:                       422      422       0  100%
========================================================================
```

---

## 6. Project Documentation & Audit Artifacts

The following formal documentation artifacts have been committed to the repository:
- `docs/adr/ADR-0012-app-identity-and-build-environment-selection.md` (Architecture Decision Record — Marked **Implemented**)
- `docs/phases/phase-AL/AL13/AL13_BASELINE_AUDIT_REPORT.md` (Baseline Audit & Checkpoint Plan)
- `docs/phases/phase-AL/AL13/AL13_IMPLEMENTATION_ARCHITECTURE.md` (System Architecture & Pipeline Integration)
- `docs/phases/phase-AL/AL13/AL13_DEFECT_REGISTER.md` (Formal Register of DEF-AL13-001 through 009)
- `docs/phases/phase-AL/AL13/AL13_INCIDENT_RCA_LEDGER.md` (Root Cause Analysis, Initial Tries & Fixes)
- `docs/phases/phase-AL/AL13/VERIFICATION_REPORT.md` (Automated & Invariant Verification Matrix)
- `docs/phases/phase-AL/AL13/AL13_COMPLETION_REPORT.md` (Milestone Completion Sign-off)

---

## Conclusion & Recommendation

Milestone AL-13 fulfills all functional, architectural, and security requirements without incurring technical debt or modifying core provider interfaces. The branch `feature/AL13-build-experience` is clean, all 422 tests are passing, and all quality gates are satisfied.

**Recommendation:** Proceed with tagging `v-AL-13` and merging into main development branch.