# AL-12 Architecture & Implementation Decision Record

**Project:** Nomad  
**Milestone:** AL-12 — Android Starter Templates & Project Creation  
**Status:** Approved  
**Date:** March 2025  

---

## Context

Nomad allows users to create Web and Android applications on mobile. In AL-11, Android project creation was hardcoded to a single starter: the interactive Counter Demo. AL-12 expands this capability by introducing four new presentation-ready Android templates:

1. **Memo** — Notes Manager
2. **Penny** — Expense Tracker
3. **Progress** — Learning & Skill Tracker
4. **GoodHours** — Volunteer Activity Tracker

---

## Architectural Principles & Decisions

### 1. Application Independence Requirement

Every Android starter template represents a complete, self-contained Android application. Each template owns its:

- Application entry point (`MainActivity.kt`)
- Application UI and navigation (Jetpack Compose Material 3)
- Data models
- State management
- Local persistence
- Sample data
- Application-specific business logic

Sharing across templates is strictly prohibited for UI widgets, data models, persistence, and business logic. No shared Nomad runtime or cross-template mobile framework shall be introduced.

### 2. Infrastructure Sharing

Templates share only:

- Android Gradle configuration (`build.gradle.kts`, `settings.gradle.kts`, `app/build.gradle.kts`)
- Manifest generation (`AndroidManifest.xml`)
- Pinned toolchain dependencies (AGP 8.7.3, Kotlin 2.0.21, Compose BOM 2024.12.01)
- Template selection and project file generation dispatch mechanism
- Cloud and on-device build worker pipelines

### 3. Zero-Dependency Local Persistence

To maintain 100% build reliability without altering Gradle dependencies or introducing Room / KSP compile-time code generation risks:

- Local persistence across all four new templates is implemented using Android framework built-in storage: **`android.content.SharedPreferences`** and/or private file storage (`context.filesDir`).
- Data is serialized as structured JSON / key-value stores.
- Demonstrates resilient local data retention across application restarts without risk to build reproducibility.

### 4. Cohesive Material 3 Visual Design Language

All four applications adhere to standard Material 3 design guidelines:

- Modern color schemes with distinct template accent identities:
  - **Memo:** Warm Amber / Slate (`0xFFD97706`)
  - **Penny:** Emerald / Teal (`0xFF059669`)
  - **Progress:** Indigo / Violet (`0xFF4F46E5`)
  - **GoodHours:** Rose / Coral (`0xFFE11D48`)
- Consistent card spacing, typography hierarchy, functional forms, and clear empty states.

---

## File Map Architecture

```text
apps/nomad_mobile/lib/data/templates/
├── android_starter_template.dart         # Template enum & metadata
├── android_template.dart                 # Base Android build files (Protected)
├── android_template_config.dart          # Counter Demo generator (Protected)
├── android_template_generator.dart       # Generator dispatcher & Gradle customizer
├── web_template.dart                     # Web boilerplate (Protected)
└── starters/
    ├── memo_starter.dart                 # Memo Kotlin source provider
    ├── penny_starter.dart                # Penny Kotlin source provider
    ├── progress_starter.dart             # Progress Kotlin source provider
    └── good_hours_starter.dart           # GoodHours Kotlin source provider
```

---

## Rollback & Safety Guarantee

- If any template generator fails, project creation rolls back SQLite transactions.
- Counter Demo remains the default (`AndroidStarterTemplate.counter`).
- If no template is specified, generation defaults to Counter Demo with identical output to AL-11.