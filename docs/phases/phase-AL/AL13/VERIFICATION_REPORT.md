# AL-13 Verification & Validation Report

**Project:** Nomad  
**Milestone:** AL-13 — Build Experience & App Identity  
**Baseline Tag:** `v-AL-12` (`5b3e56c`)  
**Branch:** `feature/AL13-build-experience`  
**Date:** March 2025  

---

## 1. Automated Verification Summary

| Test Suite | Tests Run | Passed | Failed | Status |
|---|---|---|---|---|
| **Nomad Core Packages** (`packages/nomad_core`) | 20 | 20 | 0 | **PASSED** |
| **Nomad Mobile App** (`apps/nomad_mobile`) | 402 | 402 | 0 | **PASSED** |
| **Dart Analyzer** (`flutter analyze`) | All packages | 0 errors | 0 warnings | **CLEAN** |

---

## 2. Invariant & Regression Checks

### 2.1 Package / Application ID Invariant
- **Invariant:** Application ID (`com.example.nomaddemo`, template namespaces) and package identifiers must never be mutated or overridden by display name customization.
- **Verification:** Verified across all 5 starter templates (`Counter Demo`, `Memo`, `Penny`, `Progress`, `GoodHours`) in `test/data/templates/al13_starter_template_compatibility_test.dart`.
- **Result:** **PASSED**. Manifest `android:label` is dynamically patched in-memory during build request assembly, leaving SQLite file nodes and starter template source trees 100% pristine.

### 2.2 Template Source Code Immutability
- **Invariant:** Original project files stored in SQLite and template generator definitions remain untouched.
- **Verification:** Pre-build and post-build database contents compared; file node hashes unchanged.
- **Result:** **PASSED**.

### 2.3 SHA-256 Binary Integrity Invariant
- **Invariant:** Remote runner and local builds must compute and verify SHA-256 checksums against the actual produced `.apk` bytes regardless of custom filename.
- **Verification:** `ArtifactManager.storeArtifact(customFileName: ...)` stores file under sanitized name, writes metadata with exact byte hash, and preserves collision history via timestamped archiving (`$baseName-${timestamp}.apk`).
- **Result:** **PASSED**.

### 2.4 Strict Zero-Silent-Fallback
- **Invariant:** When a developer manually selects a build environment (e.g., `remoteRunner`), the system must strictly target that environment. If unavailable, it must fail fast with a descriptive error and never silently fall back to `hostLocal` or `onDeviceCompanion`.
- **Verification:** Tested in `test/android_build/providers/build_orchestrator_test.dart` and `test/ui/android/build_environment_selector_test.dart`.
- **Result:** **PASSED**.

### 2.5 Security & Path Traversal Immunity
- **Invariant:** Custom APK filenames must never contain directory traversal sequences (`../`, `..\`, `/`, `\`), null bytes, or dangerous file extensions.
- **Verification:** Unit tested in `test/android_build/artifact_manager_test.dart` and `test/models/app_identity_settings_test.dart`.
- **Result:** **PASSED**. Traversal attempts throw `ArgumentError` and are rejected before reaching filesystem APIs.

---

## 3. Capability-by-Capability Validation Matrix

| Capability | Scope / Component | Test Files | Status |
|---|---|---|---|
| **App Identity Data Model** | `AppIdentitySettings`, validation, XML escaping | `test/models/app_identity_settings_test.dart` | **PASSED** |
| **Persistence (SQLite v3)** | `BuildSettingsRepository`, migration from v2 | `test/data/repositories/build_settings_repository_test.dart` | **PASSED** |
| **Artifact Management** | `ArtifactManager`, custom naming, collision archiving | `test/android_build/artifact_manager_test.dart` | **PASSED** |
| **Identity UI Section** | `AppIdentitySection`, real-time sync, validation UI | `test/ui/android/app_identity_section_test.dart` | **PASSED** |
| **Build Pipeline Identity** | Manifest label patching across Cloud/Local/Companion providers | `test/android_build/android_build_service_test.dart` | **PASSED** |
| **Environment Selection UI** | `BuildEnvironmentSelector`, status probing, badges | `test/ui/android/build_environment_selector_test.dart` | **PASSED** |
| **Targeted Probing & Routing** | `BuildOrchestrator.selectOptimalProvider`, `preferredProviderId` | `test/android_build/providers/build_orchestrator_test.dart` | **PASSED** |
| **Starter Template Compatibility** | 5 starter templates with custom identity builds | `test/data/templates/al13_starter_template_compatibility_test.dart` | **PASSED** |

---

## 4. Defect & RCA Traceability

All defects encountered during milestone implementation were captured in `AL13_DEFECT_REGISTER.md` and investigated in `AL13_INCIDENT_RCA_LEDGER.md`:

| Defect ID | Severity | Summary | Resolution Status |
|---|---|---|---|
| `DEF-AL13-001` | Medium | Material ancestor missing in `AppIdentitySection` test harness | **RESOLVED & VERIFIED** |
| `DEF-AL13-002` | Medium | Sync toggle controller listener collision in widget tests | **RESOLVED & VERIFIED** |
| `DEF-AL13-003` | High | Sanitizer stripped path traversal before rejection check | **RESOLVED & VERIFIED** |
| `DEF-AL13-004` | Low | Missing `escapedXmlDisplayName` instance getter on model | **RESOLVED & VERIFIED** |
| `DEF-AL13-005` | Medium | Build service mock override mismatch in existing test suites | **RESOLVED & VERIFIED** |
| `DEF-AL13-006` | High | `BuildOrchestrator` aborted search on first probe failure | **RESOLVED & VERIFIED** |
| `DEF-AL13-007` | Medium | Diagnostics sheet missing imports for environment selector | **RESOLVED & VERIFIED** |
| `DEF-AL13-008` | Medium | Template compatibility test parsed deprecated manifest package attribute | **RESOLVED & VERIFIED** |
| `DEF-AL13-009` | High | Diagnostics sheet probe handler collapsed sequential provider errors | **RESOLVED & VERIFIED** |

---

## 5. Final Release Verdict

**Milestone AL-13: APPROVED FOR RELEASE.**  
All automated checks, architectural constraints, and invariant protections verified successfully with 0 regressions.
