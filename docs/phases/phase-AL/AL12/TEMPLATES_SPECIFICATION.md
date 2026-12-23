# AL-12 Android Starter Templates — Technical Specification
**Project:** Nomad  
**Milestone:** AL-12 — Android Starter Templates & Project Creation  
**Status:** Approved & Implemented  
**Date:** March 2025  

---

## 1. Overview & Template Matrix

Nomad AL-12 equips developers with five distinct Android starter templates selectable during project creation. Each starter is a self-contained, presentation-ready Jetpack Compose application with its own package namespace, theme, data models, persistence mechanism, and interactive user journeys.

| Starter Template | Package Namespace | Primary Color | Storage Mechanism | Target Use Case & Capabilities |
|---|---|---|---|---|
| **Counter Demo** *(Default)* | `com.nomad.lab` | `#6200EE` / M3 Default | In-memory State | Baseline increment/decrement/reset counter; byte-identical to AL-11. |
| **Memo** | `com.nomad.memo` | `#D97706` (Amber) | SharedPreferences + JSON | Quick notes, search, category chips, pinning, archiving, creation sheet. |
| **Penny** | `com.nomad.penny` | `#059669` (Emerald) | SharedPreferences + JSON | Expense tracker, total balance card, expense/income breakdown, filter chips, transaction logger. |
| **Progress** | `com.nomad.progress` | `#4F46E5` (Indigo) | SharedPreferences + JSON | Habit & learning goal tracker, daily study streaks, milestone progress bars, quick log modal. |
| **GoodHours** | `com.nomad.goodhours` | `#E11D48` (Rose) | SharedPreferences + JSON | Volunteer activity & hours tracker, opportunity discovery, local registration, hours record modal. |

---

## 2. Template Architecture & Isolation Model

### Zero Cross-Template Leaks
- Every template lives in its dedicated package directory: `app/src/main/java/com/nomad/<name>/`.
- Each template provides its own `MainActivity.kt`, domain models, local storage repository, and Compose UI screens.
- No shared runtime module or shared runtime classes exist between templates.
- Project dispatch occurs purely at creation time via `AndroidTemplateGenerator`.

### Persistence Protocol
All starter templates utilize Android's built-in `SharedPreferences` and `org.json` (`JSONArray`, `JSONObject`) to avoid heavy third-party ORM dependencies (e.g., Room, KSP, SQLDelight) that could destabilize offline build speeds or require external compiler plugins:
1. On initialization (`AppStore(context)`), data is deserialized from `SharedPreferences`.
2. If storage is empty, deterministic sample seed data is populated automatically to give new users an immediate, visually complete experience.
3. Every mutating user action (adding a note, logging an expense, recording a study session, saving volunteer hours) serializes immediately back to `SharedPreferences` and triggers Compose state updates.

---

## 3. Template Specifications

### 3.1 Counter Demo (`com.nomad.lab`)
- **Files:** `MainActivity.kt`
- **Theme:** Default Compose Material 3 theme.
- **Components:** `CounterApp`, interactive counter controls (`+`, `-`, `Reset`), greeting card.
- **Guarantee:** Output is byte-identical to AL-11 baseline (`AndroidTemplateConfig`).

### 3.2 Memo — Notes Manager (`com.nomad.memo`)
- **Files:**
  - `MainActivity.kt`: Entry point and `MemoTheme` configuration.
  - `NoteModels.kt`: `Note` data class (`id`, `title`, `content`, `category`, `colorHex`, `isPinned`, `isArchived`, `updatedAtMillis`), `NoteCategory` enum (`ALL`, `WORK`, `PERSONAL`, `IDEAS`, `URGENT`).
  - `NoteStore.kt`: Local JSON persistence with 3 sample seed notes.
  - `MemoApp.kt`: Search bar, category filter row, pinned note section, regular note grid, floating action button, and note creation bottom sheet.

### 3.3 Penny — Expense Tracker (`com.nomad.penny`)
- **Files:**
  - `MainActivity.kt`: Entry point and `PennyTheme` configuration.
  - `ExpenseModels.kt`: `Transaction` data class (`id`, `title`, `amount`, `category`, `type`, `dateMillis`, `notes`), `TransactionType` (`EXPENSE`, `INCOME`), `TransactionCategory` (`FOOD`, `TRANSPORT`, `SHOPPING`, `BILLS`, `ENTERTAINMENT`, `SALARY`, `OTHER`).
  - `ExpenseStore.kt`: Balance aggregation logic, JSON persistence, and seed transactions.
  - `PennyApp.kt`: Summary balance card (Net Balance, Total Income, Total Expenses), type filter tabs, categorized transaction list, and Add Transaction bottom sheet.

### 3.4 Progress — Learning & Skill Tracker (`com.nomad.progress`)
- **Files:**
  - `MainActivity.kt`: Entry point and `ProgressTheme` configuration.
  - `LearningModels.kt`: `SkillGoal` (`id`, `title`, `category`, `targetHours`, `completedHours`, `streakDays`, `colorHex`, `milestones`), `StudySession` (`id`, `goalId`, `durationMinutes`, `notes`, `dateMillis`).
  - `LearningStore.kt`: Streak counter logic, session history, JSON persistence, and seed goals.
  - `ProgressApp.kt`: Daily streak header badge, skill goal cards with animated linear progress indicators, quick study session logger modal, and session history feed.

### 3.5 GoodHours — Volunteer Activity Tracker (`com.nomad.goodhours`)
- **Files:**
  - `MainActivity.kt`: Entry point and `GoodHoursTheme` configuration.
  - `VolunteerModels.kt`: `Opportunity` (`id`, `title`, `organization`, `category`, `location`, `requiredHours`, `spotsLeft`, `isRegistered`), `ActivityRecord` (`id`, `opportunityId`, `opportunityTitle`, `organization`, `hoursLogged`, `completedDateMillis`, `notes`).
  - `VolunteerStore.kt`: Total volunteer hours and impact metric aggregation, JSON persistence, and seed volunteer opportunities.
  - `GoodHoursApp.kt`: Volunteer impact summary card (Hours Contributed, Causes Supported, Active Registrations), filterable opportunity list with local registration toggle, and Log Hours bottom sheet.

---

## 4. UI/UX Integration in Nomad Mobile

In Nomad's mobile app, `ProjectsView` presents an intuitive template selector:
- Appears when the user selects the "Android" platform.
- Dropdown items display the template icon, human-readable name, and a concise summary badge.
- Default selection is `Counter Demo` to preserve established user expectations.
- When confirmed, `ProjectCreationService` passes the selected `AndroidStarterTemplate` enum to `AndroidTemplateGenerator.generate()`.
