# Nomad — Architecture & Engineering Principles

## 1. Product Vision
Nomad is a **mobile-first development lab** enabling developers to build small, real applications directly from phones and tablets. It is not intended to be a heavyweight desktop IDE squeezed onto a mobile screen, nor a permanent cloud VM client. It is a lightweight, local-first development studio that delegates heavy computation on demand.

---

## 2. Core Architectural Pillars
Nomad is architected around five locked principles:

### 2.1 Hybrid Execution
Compute runs in the simplest and closest tier that makes sense:
- **Local (Mobile Device):** Lightweight, latency-sensitive operations (editing, tree parsing, local project management, local file changes, embedded web resource serving).
- **Personal Runner (On-Device / PC / Home Server):** Local compilation, packaging, and builds without cloud cost (e.g. on-device Termux companion daemon or workstation agent).
- **Cloud Runner / Cloud Build API:** Elastic, containerized build execution (`cloud-build-worker`) orchestrated by an asynchronous API (`cloud-build-api`) for on-demand cloud compilation and verifiable artifact delivery.

### 2.2 Contract-Driven Design
Capabilities communicate strictly across defined interfaces/contracts (e.g., `WorkspaceContract`, `ProjectContract`, `FileContract`, `BuildProvider`, `RunnerContract`). Contracts declare *what* a capability promises, isolating implementation details.

### 2.3 Capability-Oriented Structure
Capabilities (e.g., Projects, File Explorer, Web Lab, Android Lab, Runner) are added modularly. Cross-cutting features should be introduced as distinct capabilities rather than intertwined into unrelated code.

### 2.4 Evolution-Compatible
Future technology shifts (e.g., migrating from local storage to alternative storage engines, switching transport from HTTP to gRPC) must not necessitate a complete rewrite of domain logic or user interfaces.

### 2.5 Strict Module Boundaries
- `nomad_core`: Pure Dart domain primitives, entities, contracts, and exceptions. Zero Flutter UI dependencies.
- `nomad_mobile`: Presentation layer, responsive layouts, device interactions, and state binding.
- `cloud-build-worker`: Isolated Python worker and Docker build environment for headless APK compilation.
- `cloud-build-api`: Lightweight asynchronous FastAPI build service with SQLite WAL persistence and artifact lifecycle delivery.

```text
┌─────────────────────────────────────────────────────────────────────────┐
│                              nomad_mobile                               │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│                    Flutter UI / Presentation                         │  │
│    AppShell · ProjectsView · WorkspaceView · EditorView · WebPreview │  │
│  └─────────────────────────────────┬─────────────────────────────────┘  │
│                                    │                                    │
│  ┌─────────────────────────────────▼─────────────────────────────────┐  │
│                      Infrastructure & Storage                        │  │
│  LocalProjectRepository ──► AppDatabase (SQLite / sqflite)           │  │
│  LocalWorkspaceRepository ──► AppDatabase (file_nodes table)         │  │
│  LocalFileContentRepository ──► Filesystem (nomad_workspaces/)       │  │
│  BuildOrchestrator ──► Companion / Local / Cloud Providers           │  │
│  └─────────────────────────────────┬─────────────────────────────────┘  │
└────────────────────────────────────┼────────────────────────────────────┘
                                     │
                                     ▼  (Domain Contracts & Primitives)
┌─────────────────────────────────────────────────────────────────────────┐
│                               nomad_core                                │
│                       (Pure Dart Domain Logic)                          │
│                                                                         │
│   Entities & Enums:       Contracts:            Errors & IDs:           │
│   • Project               • ProjectRepository   • EntityId              │
│   • ProjectType           • WorkspaceRepository • NomadException        │
│   • FileNode              • FileContentRepo     • DomainException       │
│   • FileNodeType                                • ContractViolationEx   │
└─────────────────────────────────────────────────────────────────────────┘

                                     │
                   (On-Demand Build Delegation Tier)
                                     ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                             cloud-build-api                             │
│                  (FastAPI Orchestration & Delivery)                     │
│  • Async Build Admission (`POST /builds`)                              │
│  • SQLite WAL Persistence & Recovery (`workspaces/nomad_builds.db`)     │
│  • 4-State Artifact Lifecycle (`AVAILABLE`, `EXPIRED`, etc.)            │
│  • Verified SHA-256 Streaming (`GET /builds/{id}/artifact`)             │
└────────────────────────────────────┬────────────────────────────────────┘
                                     │
                                     ▼ (Workspace Execution)
┌─────────────────────────────────────────────────────────────────────────┐
│                           cloud-build-worker                            │
│                 (Containerized / Local Execution Engine)                │
│  • Workspace Manifest Materializer & File Ingestion                     │
│  • Isolated Gradle Android Toolchain Execution                          │
│  • Output Harvester & JSON Execution Report Generation                  │
└─────────────────────────────────────────────────────────────────────────┘
```

## 3. Contract Governance Model
Contracts represent system-level engineering invariants:

- **Developer:** Defines, versions, and evolves contracts and architectural policies.
- **Admin (Future):** Configures authorized policies and operational capabilities.
- **User:** Utilizes capabilities strictly permitted by policy; cannot modify or bypass architectural contracts.

## 4. Repository Layout
```text
nomad/
├── apps/
│   └── nomad_mobile/       # Flutter client studio (Phone + Tablet)
├── packages/
│   └── nomad_core/         # Pure Dart domain models & contracts
├── cloud-build-api/        # FastAPI build orchestration & artifact delivery engine
├── cloud-build-worker/     # Independent Android APK build worker & container
├── docs/
│   ├── ARCHITECTURE.md     # Engineering principles & architecture
│   ├── adr/                # Architecture Decision Records (ADR-0001 to ADR-0011)
│   └── phases/             # Phase and sprint completion documentation
└── .github/
    └── workflows/          # Automated CI verification workflows
```

## 5. Subsystem Evolution Summary
- **Seed Phase (S0.0.1 – S0.0.6):** Domain models, SQLite metadata, filesystem workspace, multi-file editor, adaptive responsive layouts.
- **Multi-File & Web Lab (MF-1 – MF-4, WX-1 – WX-3):** Embedded HTTP resource server, binary-safe assets, touch-resizable panels, Live Activity diagnostic streaming.
- **Live Connectivity & Transport (LC-1 – LC-3, NT):** WebRTC DataChannel transport and virtual system routing.
- **Android Lab Phase (AL-0 – AL-7):**
  - **AL-1 – AL-4 / MS-AL4-MERGE:** Android project generation, on-device companion daemon protocol, orchestrator & provider integration.
  - **AL-5:** Cloud build worker container, manifest materializer, pinned Gradle/AGP/Android toolchain.
  - **AL-6:** Cloud build API, FastAPI async build scheduler, subprocess worker execution, structured error diagnostics.
  - **AL-7:** SQLite WAL persistence, crash restart recovery, explicit 4-state artifact lifecycle (`AVAILABLE`, `EXPIRED`, `MISSING`, `DELETED`), and SHA-256 verified streaming.