# ADR-004: API Framework Selection

- **Status:** Accepted (confirmed in the AL-6 architecture review, 2026-12-19)
- **Date:** 2026-12-19
- **Sprint:** AL-6

---

## Context
AL-6 requires an HTTP API exposing the AL-5 cloud build worker: build submission, status tracking, artifact delivery, input validation, and self-documentation. The AL-5 worker deliberately uses only the Python standard library.

## Decision
Use **FastAPI** (with `uvicorn` and `pydantic`) for the API layer.

## Alternatives Considered
| Option | Pros | Cons | Verdict |
|---|---|---|---|
| `http.server` (stdlib) | zero dependencies | manual routing/validation/docs, error-prone | Rejected |
| Flask | simple, mature | manual validation, weak async, extension sprawl | Rejected |
| Django REST | full-featured | heavyweight, overkill | Rejected |
| FastAPI | declarative validation, OpenAPI docs, async, typed | new dependency | **Selected** |

## Consequences
- **Positive:** declarative validation, automatic OpenAPI/Swagger docs, typed models, async support for later sprints.
- **Negative:** introduces `fastapi`/`uvicorn`/`pydantic` dependencies in the API layer.
- **Neutral:** the AL-5 worker remains stdlib-only; the constraint is not extended to the API layer (reviewer-confirmed trade-off). The API contract is defined independently of the framework; replacing the implementation later does not require a contract change.

## Review Note
Direction approved in the AL-6 architecture review. This ADR was recorded as Accepted only after that review completed.