# AL-13 Implementation Architecture

**Project:** Nomad  
**Milestone:** AL-13 — Build Experience & App Identity  
**Status:** Implemented  
**Date:** March 2025  

---

## 1. Architectural Scope & Objectives

Milestone AL-13 delivers two major developer experience capabilities to the Nomad mobile build system without requiring a rewrite of the underlying build engine or provider contracts:

1. **Custom App Identity:** Developer control over the application display name (`android:label`) and the generated APK artifact filename (`*.apk`), with persistence per project.
2. **Developer-Controlled Build Environment Selection:** Explicit manual targeting of supported build providers (`remoteRunner` / Codespaces, `hostLocal` / Windows, `onDeviceCompanion` / Termux) with strict zero-silent-fallback, availability health probes, and global/project preference persistence.

---

## 2. System Architecture & Component Interactions

```text
┌────────────────────────────────────────────────────────────────────────┐
│ BuildDiagnosticsSheet                                                  │
│ ┌───────────────────────────────┐ ┌───────────────────────────────┐  │
│ │ AppIdentitySection            │ │ BuildEnvironmentSelector      │  │
│ │ (Display Name, APK File Name) │ │ (Auto, Cloud, Local, Termux)  │  │
│ └───────────────┬───────────────┘ └───────────────┬───────────────┘  │
└──────────────────┼──────────────────────────────────┼──────────────────┘
                   ▼                                  ▼
┌────────────────────────────────────────────────────────────────────────┐
│ BuildSettingsRepository                                                │
│ SQLite v3 Tables: app_identity_settings, build_environment_prefs       │
└──────────────────┬──────────────────────────────────┬──────────────────┘
                   ▼                                  ▼
┌────────────────────────────────────────────────────────────────────────┐
│ AndroidBuildController                                                 │
│ - Bundles AppIdentitySettings into BuildRequest                        │
│ - Configures targetProviderId on BuildOrchestrator                     │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│ BuildOrchestrator                                                      │
│ - Probes candidate providers (Auto: optimal order; Manual: exact ID)   │
│ - Strict zero-silent-fallback when targetProviderId is specified       │
└──────────────┬───────────────────┼───────────────────┬─────────────────┘
               ▼                   ▼                   ▼
┌──────────────────────┐┌──────────────────────┐┌──────────────────────┐
│ CloudBuildProvider   ││LocalHostBuildProvider││CompanionBuildProvider│
│ (Codespaces / Remote)││ (Windows Host SDK)   ││ (Termux Daemon)      │
└──────────────┬───────┘└──────────┬───────────┘└──────────┬───────────┘
               └───────────────────┼───────────────────────┘
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│ Dynamic Manifest Patching                                              │
│ Patch snapshot AndroidManifest.xml android:label in-memory             │
│ (SQLite source tree & template generators remain UNTOUCHED)            │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│ ArtifactManager                                                        │
│ - Writes sanitized <customFileName>.apk                                │
│ - Computes & records SHA-256 byte checksum                             │
│ - Archives previous builds: <baseName>-<timestamp>.apk                 │
└────────────────────────────────────────────────────────────────────────┘

```

---

## 3. Key Design Decisions

### 3.1 SQLite Schema v3 Migration

Two new dedicated tables manage settings independently:

```sql
CREATE TABLE app_identity_settings (
  project_id TEXT PRIMARY KEY,
  display_name TEXT NOT NULL,
  apk_file_name TEXT NOT NULL,
  sync_file_name INTEGER NOT NULL DEFAULT 1,
  updated_at INTEGER NOT NULL,
  FOREIGN KEY (project_id) REFERENCES projects(id) ON DELETE CASCADE
);

CREATE TABLE build_environment_settings (
  scope_key TEXT PRIMARY KEY, -- 'global' or 'project:<id>'
  preferred_provider_id TEXT, -- NULL = Auto, 'remoteRunner', 'hostLocal', 'onDeviceCompanion'
  updated_at INTEGER NOT NULL
);

```

### 3.2 Dynamic In-Memory Manifest Patching

To protect project files from corruption:

* Workspace nodes in SQLite are never mutated during a build.
* During build request preparation, the `AndroidManifest.xml` content is retrieved, and the `android:label="..."` attribute within `<application ...>` is substituted in-memory using regex XML escaping.
* The patched string is passed directly into the build payload / materializer snapshot.

### 3.3 Path Traversal & Collision Protection in ArtifactManager

* Filenames are inspected in raw string form for directory separators (`/`, `\`) and relative traversal sequences (`..`).
* If an existing artifact with the same name exists, it is renamed to `<baseName>-<timestamp>.apk` before the new artifact is written, ensuring no historical build data is overwritten or lost.

### 3.4 Zero-Silent-Fallback

`BuildOrchestrator.selectOptimalProvider` checks:

* If `preferredProviderId != null`: ONLY probe the specified provider. If healthy, use it. If unhealthy or failing, immediately throw `UnavailableFallbackProvider(preferredProviderId, reason)`.
* If `preferredProviderId == null` (Auto): Probe providers in priority order (`localHost` -> `companion` -> `cloud`). If an earlier provider fails its probe, catch the error, log diagnostic details, and proceed to the next candidate.

---

## 4. References & Related Documents

* Architecture Decision Record: `docs/adr/ADR-0012-app-identity-and-build-environment-selection.md`
* Baseline Audit: `docs/phases/phase-AL/AL13/AL13_BASELINE_AUDIT_REPORT.md`
* Defect Register: `docs/phases/phase-AL/AL13/AL13_DEFECT_REGISTER.md`
* Incident RCA Ledger: `docs/phases/phase-AL/AL13/AL13_INCIDENT_RCA_LEDGER.md`
* Verification Report: `docs/phases/phase-AL/AL13/VERIFICATION_REPORT.md`
* Completion Report: `docs/phases/phase-AL/AL13/AL13_COMPLETION_REPORT.md`