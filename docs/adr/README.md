# Nomad — Architecture Decision Records (ADRs)

This directory documents all significant architectural decisions made within the Nomad project.

## Index of Root Architectural Decisions

| ADR | Title | Status | Scope / Sprint |
|---|---|:---:|:---:|
| [ADR-0001](ADR-0001-application-boundaries.md) | Application Boundaries & Monorepo Foundation | **Accepted** | S0.0.1 |
| [ADR-0002](ADR-0002-project-persistence.md) | Project Domain Persistence & SQLite Strategy | **Accepted** | S0.0.3 |
| [ADR-0003](ADR-0003-workspace-and-file-model.md) | Workspace and File Hierarchy Domain Model | **Accepted** | S0.0.4 |
| [ADR-0004](ADR-0004-file-content-storage-and-editor.md) | File Content Persistence & Basic Editor Architecture | **Accepted** | S0.0.5 |
| [ADR-0005](ADR-0005-responsive-workspace-layout.md) | Responsive Foundation & Multi-File Workspace Layout | **Accepted** | S0.0.6 |
| [ADR-0006](ADR-0006-embedded-http-server.md) | Embedded HTTP Server for Multi-File Web Preview | **Accepted** | MF-1 |
| [ADR-0007](ADR-0007-binary-safe-file-storage.md) | Binary-Safe File Content Storage and Serving | **Accepted** | MF-3 |
| [ADR-0008](ADR-0008-workspace-move-and-resizable-panels.md) | Workspace Move Operations and Touch-Resizable Layout | **Accepted** | WX-2 |
| [ADR-0009](ADR-0009-live-activity-state-and-runtime-diagnostics.md) | Live Activity In-Memory State and Diagnostic Bridge Architecture | **Accepted** | WX-3 |
| [ADR-0010](ADR-0010-hybrid-connectivity-injection.md) | Hybrid Connectivity Capability Delivery & Virtual System Routing | **Proposed** | LC-2 |
| [ADR-0011](ADR-0011-on-device-companion-and-orchestrator-integration.md) | On-Device Companion Provider and Orchestrator Integration | **Accepted** | AL-3 |

---

## Subsystem & Phase Architecture Records

Subsystems and phases maintain localized ADRs where appropriate:

- **Cloud Build Worker (AL-5)**:
  - `docs/phases/phase-AL/AL5/decisions/ADR-001-worker-location.md` — Worker location and environment boundary
  - `docs/phases/phase-AL/AL5/decisions/ADR-002-toolchain-versioning.md` — Pinned Android build toolchain
  - `docs/phases/phase-AL/AL5/decisions/ADR-003-worker-language.md` — Python worker CLI implementation
- **Cloud Build API (AL-6 & AL-7)**:
  - `docs/phases/phase-AL/AL6/decisions/ADR-004-api-framework.md` — FastAPI framework selection
  - `docs/phases/phase-AL/AL6/decisions/ADR-005-execution-model.md` — Execution and worker invocation model
  - `docs/phases/phase-AL/AL7/decisions/ADR-006-artifact-storage-and-persistence.md` — SQLite WAL persistence and artifact storage layout
  - `docs/phases/phase-AL/AL7/decisions/ADR-007-lifecycle-and-restart-recovery.md` — 4-state lifecycle machine and restart recovery

---

## When to Write an ADR
An ADR must be created whenever:
1. A new package or architectural boundary is introduced.
2. An existing architectural constraint or communication contract is changed.
3. A major dependency, persistence engine, or execution paradigm is adopted or replaced.

---

## Standard ADR Template
New ADRs should follow this structure:
```markdown
# ADR-XXXX — <Title>
## Context
What problem exists?
## Decision
What are we changing?
## Why
Why is this better?
## Alternatives Considered
What alternatives were evaluated and why were they rejected?
## Consequences
What improves? What becomes harder or requires careful handling?
## Migration
How do we move safely from the previous design?
## Status
Accepted / Proposed / Superseded
