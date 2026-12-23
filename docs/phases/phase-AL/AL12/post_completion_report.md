# Engineering Handover & Post-Completion Technical Report

**Sprint:** AL-12 — Android Starter Templates & Project Creation
**To:** Senior Engineering / Tech Lead
**From:** Mobile Application Architecture
**Branch:** `feature/AL12-android-starter-templates`
**Baseline:** `da07209` (tag `v-AL-11.0`)
**Status:** **Implemented, Fully Verified, Production-Ready**

---

## 1. Executive Summary

Sprint AL-12 expands Nomad's Android project creation from a single hardcoded Counter Demo into a catalog of **five independent, presentation-ready Android starter templates**. Users now select a starter during project creation via a template dropdown in the mobile UI, and the generator dispatches to the appropriate fully self-contained Jetpack Compose application.

All work was verified against a strict set of invariants: zero regression to the AL-11 Counter Demo (byte-identical output), zero changes to Web project scaffolding, full Cloud Build Worker compatibility, and complete isolation between templates. The sprint closes with **368/368 mobile tests passing**, **12/12 worker tests passing**, and a **clean analyzer run**.

---

## 2. What Was Implemented

### 2.1 Template Selection Layer

**`AndroidStarterTemplate` enum** (`lib/data/templates/android_starter_template.dart`)
Defines the five templates with display metadata (human-readable name, summary, icon) used by the UI:

| Template | Package | Color Identity |
|---|---|---|
| Counter Demo (default) | `com.nomad.lab` | M3 default |
| Memo — Notes Manager | `com.nomad.memo` | Amber `#D97706` |
| Penny — Expense Tracker | `com.nomad.penny` | Emerald `#059669` |
| Progress — Learning Tracker | `com.nomad.progress` | Indigo `#4F46E5` |
| GoodHours — Volunteer Tracker | `com.nomad.goodhours` | Rose `#E11D48` |

**Projects View integration** (`lib/ui/projects_view.dart`)
A `DropdownButtonFormField` appears when the user selects the Android platform during project creation. Counter Demo is pre-selected to preserve established behavior. The selection flows through `ProjectCreationService` into the generator.

### 2.2 Generator Dispatcher

**`AndroidTemplateGenerator`** (`lib/data/templates/android_template_generator.dart`)
A single dispatch point with two paths:

- **Counter path** — delegates unchanged to `AndroidTemplateConfig` (AL-11 logic), guaranteeing byte-identical output.
- **Starter path** — `_generateStarterProject()` takes the shared Gradle/Manifest infrastructure from `AndroidTemplate.files`, then surgically customizes it:
  - Removes the default `com/nomad/lab/MainActivity.kt` (each starter ships its own).
  - Rewrites `namespace` and `applicationId` in `app/build.gradle.kts` to the template's package.
  - Injects the template's app label into `AndroidManifest.xml` and the sanitized project name into `settings.gradle.kts`.
  - Adds `androidx.compose.material:material-icons-core` with **no version pin** — resolved by the existing Compose BOM (2024.12.01), so the dependency graph stays deterministic.
  - Writes the starter's Kotlin sources under `app/src/main/java/<package>/`.

### 2.3 The Four Starter Applications

Each starter ships exactly 4 Kotlin files following an identical internal architecture — entry point, models, store, UI:

**Memo** (`com.nomad.memo`) — `MainActivity.kt`, `NoteModels.kt`, `NoteStore.kt`, `MemoApp.kt`
Notes with title/content/category/pin/archive state, real-time search, category filter chips (Work, Personal, Ideas, Urgent), pinned section, and a note-creation bottom sheet. Seeds 3 sample notes on first launch.

**Penny** (`com.nomad.penny`) — `MainActivity.kt`, `ExpenseModels.kt`, `ExpenseStore.kt`, `PennyApp.kt`
Transaction ledger with typed entries (income/expense), net balance summary card aggregating totals, type filter tabs, category breakdown (Food, Transport, Shopping, Bills, Entertainment, Salary, Other), and an add-transaction sheet with decimal keyboard input.

**Progress** (`com.nomad.progress`) — `MainActivity.kt`, `LearningModels.kt`, `LearningStore.kt`, `ProgressApp.kt`
Skill goals with target/completed hours and animated linear progress, daily study streak badge, a quick study-session logging sheet, and a chronological session history feed.

**GoodHours** (`com.nomad.goodhours`) — `MainActivity.kt`, `VolunteerModels.kt`, `VolunteerStore.kt`, `GoodHoursApp.kt`
Volunteer opportunity discovery with seeded community opportunities, local registration toggle, impact summary card (hours contributed, causes supported, active registrations), and a record-hours bottom sheet with notes.

### 2.4 Persistence Design

All four starters persist via Android's built-in `SharedPreferences` with `org.json` (`JSONObject`/`JSONArray`) serialization — a deliberate constraint from the milestone spec:

1. Store initializes by deserializing from preferences.
2. Empty storage triggers deterministic seed data so a freshly installed starter is immediately presentable.
3. Every mutation serializes immediately back and triggers Compose state updates.

**No Room, no KSP, no SQLDelight, no new third-party dependencies.** This keeps generated projects buildable on cold Cloud Build Worker containers without compiler-plugin resolution risk.

---

## 3. Problems Encountered & Mitigations

### 3.1 `DropdownButtonFormField` Deprecation Warning

**Problem:** The `value:` parameter on `DropdownButtonFormField` is deprecated in the pinned Flutter SDK, producing an analyzer warning on the new UI code.

**Mitigation:** Applied `// ignore: deprecated_member_use` at the call site, consistent with the pre-existing pattern used elsewhere in the codebase for the same widget. Verified the surrounding code was already following this convention before applying it — no deviation introduced. A future Flutter SDK bump should sweep these suppressions globally rather than per-file.

### 3.2 Placeholder Dead-Code Analyzer Warnings

**Problem:** While implementing starters incrementally (Memo → Penny → Progress → GoodHours), the dispatcher temporarily carried `_pennyPlaceholderFiles` and `_progressPlaceholderFiles` methods. Once the real starters landed, these became dead code and the analyzer flagged them.

**Mitigation:** Removed the placeholder methods entirely in the same block that landed the GoodHours starter, and rewrote `android_template_generator.dart` cleanly so the final file contains only live dispatch code. Verified with a zero-warning analyzer run.

### 3.3 E2E Test Assumed a `WebTemplate.files` Getter

**Problem:** The end-to-end integration test initially asserted `WebTemplate.files` — a getter that does not exist. `WebTemplate` exposes three static consts: `indexHtml`, `styleCss`, `scriptJs`. The test file failed compilation (`Member not found: 'files'`).

**Mitigation:** Inspected `web_template.dart` directly, aligned the test to the real API (asserting content markers on each const, e.g. `<!DOCTYPE html>`, `background-color: #0f172a`, `Nomad Web Lab is running!`), and removed the now-unused `android_template.dart` import. This also surfaced a useful lesson: **test against the actual API surface, not an assumed symmetry with `AndroidTemplate.files`** — the two template classes intentionally have different shapes.

### 3.4 E2E Test Asserted Worker-Supplied Files

**Problem:** The "complete project trees" test asserted the presence of `gradlew`, `gradlew.bat`, `gradle-wrapper.jar`, and `strings.xml`. These keys do not exist in `AndroidTemplate.files` — the wrapper scripts and jar are materialized by the **Cloud Build Worker**, not the generator, and the resource set is narrower than assumed. The test failed with `Expected: true / Actual: false` on exactly those keys.

**Mitigation:** Enumerated the actual keys in `AndroidTemplate.files` (`build.gradle.kts`, `settings.gradle.kts`, `gradle.properties`, `gradle/wrapper/gradle-wrapper.properties`, `app/build.gradle.kts`, `AndroidManifest.xml`, `MainActivity.kt`) and aligned assertions to the generator's true contract. The test now verifies what the generator is responsible for — and nothing it isn't. This clarified the ownership boundary documented in the architecture report: **generator produces source/config; worker produces wrapper binaries.**

### 3.5 Room/KSP Build-Risk Decision

**Problem:** The natural temptation for four data-persisting apps is Room — but Room requires KSP compiler plugins, which add cold-build resolution time and failure surface on ephemeral worker containers, directly conflicting with the sub-minute build goal.

**Mitigation:** Committed to `SharedPreferences` + `org.json` across all four starters per the milestone constraint, and enforced it with automated tests asserting that no starter source contains `room` or `sqldelight` references. This is now a regression-tested invariant, not just a convention.

### 3.6 Cross-Template Leakage Risk

**Problem:** Four templates generated by string-replacement over shared base files created a real risk of namespace bleed (e.g., a Memo build referencing `com.nomad.penny`).

**Mitigation:** Built dedicated isolation tests into both the per-starter suites and the E2E suite: every generated file's content is scanned for references to *other* template packages, and each template's `MainActivity.kt` is asserted to live under its own package path. The full matrix passes — zero leakage.

---

## 4. Verification Results

```
Test Execution Summary:
- packages/nomad_core:               20 / 20 passed
- apps/nomad_mobile:                368 / 368 passed  (+45 new in AL-12)
- cloud-build-worker (pytest):       12 / 12 passed
- flutter analyze:                    0 issues
```

**Invariant proofs (automated, repeatable):**

1. **Counter byte-identity** — `AndroidTemplateGenerator.generate(counter)` compared file-by-file against AL-11 `AndroidTemplateConfig` output. Identical.
2. **Web untouched** — `WebTemplate` content markers verified unchanged.
3. **Worker compatibility** — materializer tests confirm arbitrary `app/src/main/java/<package>/` paths are written safely, and the default `MainActivity.kt` suppression engages when user Kotlin sources exist.
4. **Isolation matrix** — all 5 templates × 4 foreign packages scanned; zero cross-references.

**Commits on branch (7 total):**

| Commit | Content |
|---|---|
| `8dd931a` | Memo starter, generator dispatcher, UI selector, tests |
| `12997f0` | Penny starter + tests |
| `faeaa65` | Progress starter + tests |
| `fa5d316` | GoodHours starter, generator cleanup, tests |
| `5248ca9` | E2E integration suite (initial) |
| `859153f` | E2E fix — WebTemplate API alignment |
| `2a9daa0` | E2E finalization — generator contract alignment |

**Documentation delivered** in `docs/phases/phase-AL/AL12/`: baseline audit, architecture decision record, templates specification, verification report, sprint completion report, and this handover.

---

## 5. Recommendations for Review & Next Steps

1. **Physical device smoke-test** — install one generated APK per starter on a physical device to validate seed data, persistence across process death, and theme rendering (mirrors the open device-validation pattern from AL-10).
2. **Worker cold-build timing** — measure a cold build of a `material-icons-core` project on a fresh container; if BOM resolution exceeds budget, consider pre-warming the dependency in the worker image (candidate for AL-13).
3. **Deprecation sweep** — schedule removal of the `DropdownButtonFormField` suppressions alongside the next Flutter SDK upgrade.

---

**Sign-off request:** AL-12 meets all acceptance criteria with a fully green automated suite and complete documentation. Requesting senior review and merge approval for `feature/AL12-android-starter-templates`.