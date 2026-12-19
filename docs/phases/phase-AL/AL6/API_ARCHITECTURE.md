# AL-6 API Architecture

**Version:** 1.0  
**Date:** 2025-01-XX  
**Status:** Proposed

---

## 1. Architecture Overview

### Design Principles
1. **Minimal:** Smallest architecture that satisfies requirements
2. **Independent:** API layer does not modify AL-5 worker
3. **Testable:** Each component independently testable
4. **Documented:** All decisions recorded in ADRs

### High-Level Architecture
```text
┌─────────────────┐     ┌─────────────────┐     ┌─────────────────┐
│ External        │────▶│ Cloud Build     │────▶│ AL-5 Worker     │
│ Client          │◀────│ API (FastAPI)   │◀────│ execute_build() │
└─────────────────┘     └─────────────────┘     └─────────────────┘
                                │
                                ▼
                        ┌─────────────────┐
                        │ Build State     │
                        │ (in-memory)     │
                        └─────────────────┘
```

---

## 2. Component Design

### 2.1 API Layer (New)

**Framework:** FastAPI  
**Rationale:**
- Modern Python web framework
- Automatic OpenAPI/Swagger documentation
- Built-in request validation via Pydantic
- Async support (future-proof for AL-7+)
- Minimal boilerplate

**Alternatives Considered:**
| Framework | Pros | Cons | Decision |
|-----------|------|------|----------|
| Flask | Simple, mature | Manual validation, no async | Rejected |
| Django REST | Full-featured | Heavyweight, overkill | Rejected |
| `http.server` | Stdlib only | No validation, manual routing | Rejected |
| FastAPI | Validation, docs, async | New dependency | **Selected** |

**ADR:** See `decisions/ADR-004-api-framework.md`

### 2.2 Build State Manager (New)

**Purpose:** Track build lifecycle in memory

**Implementation:**
```python
class BuildStateManager:
    def __init__(self):
        self._builds: Dict[str, BuildRecord] = {}
        self._lock = threading.Lock()

    def create_build(self, build_id: str, request: BuildRequest) -> BuildRecord
    def get_build(self, build_id: str) -> Optional[BuildRecord]
    def update_status(self, build_id: str, status: BuildStatus, result: Optional[Dict] = None)
    def list_builds(self) -> List[BuildRecord]
```

- **Storage:** In-memory dictionary (Python `dict`)
- **Lifecycle:** Lost on process restart (documented limitation)

### 2.3 Build Executor (New)

**Purpose:** Execute builds in background threads

**Implementation:**
```python
class BuildExecutor:
    def __init__(self, max_workers: int = 2):
        self._executor = ThreadPoolExecutor(max_workers=max_workers)
        self._futures: Dict[str, Future] = {}

    def submit_build(self, build_id: str, input_data: Dict) -> Future
    def get_future(self, build_id: str) -> Optional[Future]
    def cancel_build(self, build_id: str) -> bool
```

- **Concurrency:** Max 2 simultaneous builds (configurable)
- **Timeout:** Handled by worker's internal timeout (default 300s)

### 2.4 AL-5 Worker (Unchanged)

**Integration:** Direct function call

```python
from cloud_build_worker.src.worker import execute_build

result = execute_build(
    input_data=input_dict,
    template_dir="/opt/nomad-worker/templates/android",
    wrapper_dir="/opt/nomad-worker/templates/gradle_wrapper",
    scratch_root="/tmp/nomad-builds",
    output_root="/tmp/nomad-outputs"
)
```

- **Boundary:** API imports and calls `execute_build()` — no subprocess, no file-based IPC

## 3. Data Flow

### 3.1 Build Submission Flow
```text
Client                API                 StateManager          Executor            Worker
  │                    │                      │                    │                  │
  │─POST /builds──────▶│                      │                    │                  │
  │                    │─create_build()──────▶│                    │                  │
  │                    │                      │─build_id──────────▶│                  │
  │                    │                      │                    │─submit_build()──▶│
  │                    │                      │                    │                  │─execute_build()
  │◀─202 {build_id}────│                      │                    │                  │
  │                    │                      │                    │                  │ (running in thread)
```

### 3.2 Status Polling Flow
```text
Client                API                 StateManager
  │                    │                      │
  │─GET /builds/{id}──▶│                      │
  │                    │─get_build()─────────▶│
  │◀─200 {status,result}                      │
```

### 3.3 Artifact Download Flow
```text
Client                API                 StateManager          FileSystem
  │                    │                      │                    │
  │─GET /builds/{id}/artifact────────────────▶│                    │
  │                    │─get_build()─────────▶│                    │
  │                    │                      │─artifact_path─────▶│
  │                    │                      │                    │─read_file()
  │◀─200 (APK bytes)   │                      │                    │
```

## 4. Build Lifecycle

### States
```text
ACCEPTED → PREPARING → BUILDING → VERIFYING → SUCCEEDED
                                             ↘ FAILED
```

### State Definitions
| State | Description | Set By |
|-------|-------------|--------|
| `ACCEPTED` | Request validated, build queued | API |
| `PREPARING` | Materializing project files | Worker |
| `BUILDING` | Gradle executing | Worker |
| `VERIFYING` | APK verification & SHA-256 | Worker |
| `SUCCEEDED` | Build complete, APK ready | Worker |
| `FAILED` | Build failed at any stage | Worker |

### Timestamps
- `submitted_at`: When API received request
- `started_at`: When worker began execution
- `completed_at`: When build finished (success or failure)

## 5. Error Handling

### Error Categories (from AL-5)
| Category | Description | Example |
|----------|-------------|---------|
| `KOTLIN_ERROR` | Kotlin compilation failed | Syntax error in `.kt` file |
| `JAVA_ERROR` | Java compilation failed | Missing import |
| `MANIFEST_ERROR` | `AndroidManifest.xml` issue | Invalid package name |
| `RESOURCE_ERROR` | Resource processing failed | Invalid resource reference |
| `TIMEOUT` | Build exceeded time limit | Gradle hung |
| `INVALID_INPUT` | Materialization failed | Path traversal attempt |
| `UNKNOWN` | Unclassified error | Unexpected exception |

### API Error Response
```json
{
  "build_id": "req-123",
  "status": "FAILED",
  "error": "Gradle execution failed with exit code 1",
  "error_category": "KOTLIN_ERROR",
  "log_tail": "e: file:///workspace/app/src/main/java/...\n..."
}
```

## 6. Security Considerations

### Input Validation
- JSON schema validation via Pydantic
- Path traversal prevention (rejects `../`, absolute paths)
- File size limits (configurable, default 10MB)
- Required fields enforcement

### Build Isolation
- Each build gets unique `{build_id}` workspace
- Workspaces are siblings, not nested
- Cleanup in `finally` block ensures workspace removal

### Artifact Access
- Artifact path never exposed directly
- API serves file content, not filesystem path
- Build ID required to access artifact

### Limitations (AL-6)
- No authentication (documented, deferred to AL-7)
- No rate limiting (single-instance assumption)
- No HTTPS enforcement (deployment concern)

## 7. Deployment Architecture

### Container Layout
```text
nomad-cloud-builder:al6
├── /opt/nomad-worker/
│   ├── src/           # AL-5 worker (unchanged)
│   ├── templates/     # Android project template
│   └── tests/         # Worker tests
├── /opt/nomad-api/
│   ├── src/           # AL-6 API (new)
│   │   ├── main.py    # FastAPI app
│   │   ├── models.py  # Pydantic models
│   │   ├── state.py   # BuildStateManager
│   │   └── executor.py# BuildExecutor
│   └── tests/         # API tests
├── /tmp/nomad-builds/ # Scratch workspaces
└── /tmp/nomad-outputs/# Build artifacts
```

### Environment Variables
| Variable | Default | Description |
|----------|---------|-------------|
| `NOMAD_WORKER_TEMPLATE_DIR` | `/opt/nomad-worker/templates/android` | Worker template path |
| `NOMAD_WORKER_WRAPPER_DIR` | `/opt/nomad-worker/templates/gradle_wrapper` | Gradle wrapper path |
| `NOMAD_SCRATCH_ROOT` | `/tmp/nomad-builds` | Build workspace root |
| `NOMAD_OUTPUT_ROOT` | `/tmp/nomad-outputs` | Artifact output root |
| `NOMAD_MAX_WORKERS` | `2` | Max concurrent builds |
| `NOMAD_API_PORT` | `8000` | API listen port |

## 8. Future Considerations (AL-7+)

- **Persistence**
  - Current: In-memory dict
  - Future: SQLite → PostgreSQL → Redis
- **Queue**
  - Current: `ThreadPoolExecutor`
  - Future: Celery → RabbitMQ → SQS
- **Artifact Storage**
  - Current: Local filesystem
  - Future: S3 → CDN
- **Authentication**
  - Current: None
  - Future: API keys → OAuth → JWT
- **Scaling**
  - Current: Single instance
  - Future: Multiple workers → Kubernetes

**Design Principle:** Current architecture doesn't block these improvements. The API contract remains stable; only implementation changes.

Architecture documented per AL-6 brief Section 13 Step 6.