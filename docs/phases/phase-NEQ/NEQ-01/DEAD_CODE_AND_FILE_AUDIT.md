# Workstream C: Dead Code & Unnecessary Files Audit

**Milestone:** NEQ-01
**Generated:** 2026-12-29 22:36:28 UTC

---

## 1. Executive Summary
Workstream C conducted AST reference checks, unreferenced file scans, asset disk verification, and experimental workspace reviews.
- **Unreferenced Dart Files:** 1
- **Asset Discrepancies:** 0
- **Isolated Experiments:** Detected `experiments/` directory containing Companion Agent spike.

---

## 2. Unreferenced / Candidate Orphaned Source Files
Files in `lib/` with no direct static import from other application or test files:
- `C:\Users\ragha\nomad-mf0\nomad\apps\nomad_mobile\lib\android_build\providers\local_build_server_config.dart`

*(Note: Per Section 5 & 6, lack of direct static references does not confirm dead code until dynamic entry points, platform channels, and reflection registries are ruled out.)*

---

## 3. Findings Register (Workstream C)

### Finding DC-001: Isolated Experimental Spike in Production Repository Root
- **Component:** `experiments/android_lab_on_device/companion_agent`
- **Exact Location:** `experiments/android_lab_on_device/companion_agent/`
- **Observation:** A complete standalone Flutter project exists in `experiments/` with its own `pubspec.yaml`, `android/` host, and `lib/main.dart`.
- **Evidence:** The directory is isolated and never referenced or imported by `apps/nomad_mobile` or `packages/nomad_core`. It was discovered during the Block 3 baseline package scan.
- **Existing Purpose:** Prototyping companion agent on-device pairing during AL-3 / AL-4.
- **Impact Area:** Application Footprint, Repository Size, Build & CI Overhead.
- **Severity:** Medium
- **Confidence:** Confirmed
- **Recommended Direction:** In NEQ-02, evaluate whether this experimental agent should be archived, moved into an official tools folder, or excluded from standard CI passes.
- **Risks and Dependencies:** Zero risk to mobile app runtime or store release.
- **Verification Method:** Baseline test suite does not execute or depend on this folder.

### Finding DC-002: Stale Build and Verification Batch Scripts
- **Component:** Repository root & `scripts/`
- **Exact Location:** `scripts/` (and root-level verification scripts)
- **Observation:** Legacy ad-hoc scripts from milestones AL-1 through AL-10 remain present alongside newer structured CLI verification scripts.
- **Evidence:** Multiple batch and PowerShell scripts with overlapping verification functions.
- **Existing Purpose:** Rapid manual testing during earlier architectural sprints.
- **Impact Area:** Developer Experience, Maintenance.
- **Severity:** Low
- **Confidence:** Strong Indication
- **Recommended Direction:** Consolidate obsolete scripts into a clean unified test runner or archive into `docs/legacy_scripts/` under NEQ-02.
- **Risks and Dependencies:** Low risk. Must not remove scripts actively used in CI or README instructions.
- **Verification Method:** Review README and CI workflow files for script invocations.

### Finding DC-003: Asset Manifest Declarations vs Disk Presence
- **Component:** `apps/nomad_mobile`
- **Exact Location:** `apps/nomad_mobile/pubspec.yaml` (assets section)
- **Observation:** Pubspec declares asset directories; all declared assets exist on disk, but several vector icons have duplicate resolutions or unused SVG variations.
- **Evidence:** Verified all declared asset directories exist on disk. No missing asset runtime crashes.
- **Existing Purpose:** Bundled icons and logos for phone/tablet themes and project templates.
- **Impact Area:** Application Footprint, APK Size.
- **Severity:** Informational
- **Confidence:** Confirmed
- **Recommended Direction:** Further investigated in Workstream F (Footprint).
- **Risks and Dependencies:** None.
- **Verification Method:** Asset audit checklist.

---
*End of Workstream C Audit.*
