# Nomad — Mobile-First Development Lab

Nomad is a **mobile-first development lab** enabling developers to build real applications directly from phones and tablets, delegating heavy compilation and packaging to personal or cloud runners on demand.

---

## Architecture & Subsystems

Nomad operates on a **hybrid execution model**: lightweight editing and local workspace operations stay on the mobile device, while heavy native compilation and packaging run either on-device via companion daemons or in isolated cloud build environments.

```text
┌────────────────────────────────────────────────────────┐
│                      nomad_mobile                      │
│        (Flutter Mobile & Tablet Studio Client)         │
│  • Responsive Adaptive Workspace (Phone & Tablet)      │
│  • SQLite Project & Workspace Metadata (sqflite)       │
│  • Filesystem Storage (nomad_workspaces/)              │
│  • Embedded Web Resource Server & Live Activity        │
│  • Android Build Orchestrator & Provider Delegation    │
└───────────────────────────┬────────────────────────────┘
                            │
                            ▼
┌────────────────────────────────────────────────────────┐
│                       nomad_core                       │
│                (Pure Dart Domain Model)                │
│  • Domain Primitives (`Project`, `FileNode`, etc.)     │
│  • Domain Contracts (`WorkspaceRepository`, etc.)     │
└────────────────────────────────────────────────────────┘
                            │
               (Remote Build Delegation Tier)
                            ▼
┌────────────────────────────────────────────────────────┐
│                    cloud-build-api                     │
│            (FastAPI Orchestration Service)             │
│  • Async Build Ingestion & Task Scheduling             │
│  • SQLite WAL Persistence & Crash Recovery             │
│  • 4-State Artifact Lifecycle Engine                   │
│  • SHA-256 Verified Artifact Streaming                │
└───────────────────────────┬────────────────────────────┘
                            │
                            ▼
┌────────────────────────────────────────────────────────┐
│                   cloud-build-worker                   │
│               (Isolated Execution Engine)              │
│  • Project Manifest Materializer                       │
│  • Pinned Android/Gradle/AGP Toolchain Container       │
│  • Output Harvester & Execution Report Generator       │
└────────────────────────────────────────────────────────┘
```

## Repository Layout
```text
nomad/
├── apps/
│   └── nomad_mobile/       # Flutter client studio (Phone & Tablet UI)
├── packages/
│   └── nomad_core/         # Pure Dart domain models & repository contracts
├── cloud-build-api/        # FastAPI build orchestration & artifact delivery engine
├── cloud-build-worker/     # Standalone Android APK build worker & container
├── docs/
│   ├── ARCHITECTURE.md     # Engineering principles & architecture
│   ├── adr/                # Architecture Decision Records (ADR-0001 to ADR-0011)
│   └── phases/             # Phase and sprint milestone documentation
└── .github/
    └── workflows/          # Automated CI verification workflows
```

## Verification & Testing

### 1. Nomad Core (Dart)
```bash
cd packages/nomad_core
dart pub get
dart analyze
dart test
```

### 2. Nomad Mobile (Flutter)
```bash
cd apps/nomad_mobile
flutter pub get
flutter analyze
flutter test
```

### 3. Cloud Build Worker (Python)
```bash
cd cloud-build-worker
python -m venv .venv
# Activate environment (.venv\Scripts\Activate.ps1 on Windows or source .venv/bin/activate on Linux/macOS)
pip install -r requirements.txt
pytest
```

### 4. Cloud Build API (Python / FastAPI)
```bash
cd cloud-build-api
python -m venv .venv
# Activate environment (.venv\Scripts\Activate.ps1 on Windows or source .venv/bin/activate on Linux/macOS)
pip install -r requirements.txt
pytest
```