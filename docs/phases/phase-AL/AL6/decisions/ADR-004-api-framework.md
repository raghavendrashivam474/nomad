# ADR-004: API Framework Selection

- **Status:** Accepted
- **Date:** 2025-01-XX
- **Sprint:** AL-6

---

## Context
AL-6 requires an HTTP API to expose the AL-5 cloud build worker. The API must:
- Accept build submissions
- Track build status
- Serve artifacts
- Validate input
- Document itself

The AL-5 worker uses Python standard library only (no external dependencies). We must decide whether to maintain this constraint or introduce a web framework.

## Decision
Use **FastAPI** as the API framework.

## Alternatives Considered

### Option 1: Python `http.server` (Standard Library)
- **Pros:**
  - No external dependencies
  - Maintains AL-5's stdlib-only constraint
  - Simple to understand
- **Cons:**
  - Manual request parsing
  - Manual validation
  - No automatic API documentation
  - No async support
  - Significant boilerplate for routing, error handling
  - More code to test and maintain
- **Verdict:** Rejected — too much manual work, error-prone

### Option 2: Flask
- **Pros:**
  - Lightweight
  - Mature ecosystem
  - Well-documented
  - Minimal learning curve
- **Cons:**
  - Manual request validation (need `marshmallow` or similar)
  - No async support (until Flask 2.0, still limited)
  - No automatic OpenAPI documentation
  - Requires extensions for production use
- **Verdict:** Rejected — would need multiple extensions, losing simplicity

### Option 3: Django REST Framework
- **Pros:**
  - Full-featured
  - Batteries included
  - Excellent for complex applications
- **Cons:**
  - Heavyweight for this use case
  - Steep learning curve
  - Overkill for a simple build API
  - Requires Django project structure
- **Verdict:** Rejected — too much infrastructure for the requirement

### Option 4: FastAPI
- **Pros:**
  - Automatic request validation via Pydantic
  - Automatic OpenAPI/Swagger documentation
  - Native async support (future-proof for AL-7+)
  - Type hints throughout
  - High performance (comparable to Node.js/Go)
  - Minimal boilerplate
  - Growing ecosystem
- **Cons:**
  - New external dependency
  - Slightly more magic than Flask
  - Learning curve for Pydantic models
- **Verdict:** Selected — best balance of features, simplicity, and future-proofing

## Consequences

### Positive
- Request validation is declarative and automatic
- API documentation is generated automatically (OpenAPI/Swagger UI)
- Type safety reduces bugs
- Async support enables future concurrency improvements
- Clear separation of models, routes, and business logic

### Negative
- Introduces external dependencies (`fastapi`, `uvicorn`, `pydantic`)
- Team needs to learn FastAPI patterns
- Dependency management becomes more complex

### Neutral
- AL-5 worker remains stdlib-only; API layer is separate
- Can be replaced with another framework if needed (API contract is stable)

## Dependencies
```text
fastapi>=0.100.0
uvicorn[standard]>=0.20.0
pydantic>=2.0.0
```

## Implementation Notes
- API code lives in `cloud-build-api/` directory (separate from worker)
- Worker is imported as a module: `from cloud_build_worker.src.worker import execute_build`
- Build state is in-memory (Python `dict`) for AL-6
- `ThreadPoolExecutor` handles concurrent builds

## Future Considerations
- **AL-7:** If we need persistence, add SQLAlchemy or similar
- **AL-8:** If we need WebSockets for real-time status, FastAPI supports this
- **AL-9:** If we need to scale horizontally, FastAPI works with Gunicorn/Uvicorn workers

ADR created per AL-6 brief Section 7.