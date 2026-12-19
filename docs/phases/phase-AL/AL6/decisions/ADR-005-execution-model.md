# ADR-005: Worker Integration Boundary and Execution Model

- **Status:** Accepted
- **Date:** 2026-12-19
- **Sprint:** AL-6
- **Review refs:** must-fix points A, B, C, D, F, G

---

## Context
AL-6 must invoke the AL-5 worker without modifying it. The worker lives in `cloud-build-worker/` (hyphenated directory, not importable as a package) and its modules use flat imports (`from materializer import ...`). The worker already exposes a documented CLI (`worker.py --input <json> ...`) that prints a structured result JSON to stdout and exits `0`/`1`.

The initial proposal imported the worker in-process via `sys.path` insertion. The architecture review rejected that as fragile.

## Decision
Invoke the worker through its documented CLI as a subprocess. The adapter writes the input JSON to the scratch root, runs the CLI with explicit `--template-dir`/`--wrapper-dir`/`--scratch-root`/`--output-root`, parses the result JSON from stdout, and cross-checks the exit code.

- **Honest external lifecycle:** `ACCEPTED` → `RUNNING` → `SUCCEEDED` | `FAILED`. Internal worker stages are not observable through a single CLI call and are not advertised.
- **Bounded admission:** `max_active` default `1` (measured before increasing), `max_in_flight` default `4`; excess submissions → HTTP `503`, no record created.
- **No cancellation in AL-6:** `Future.cancel()` cannot terminate a running Gradle process; the API does not promise what it cannot deliver.
- **Retention:** artifact TTL 1h, record TTL 24h, record cap 500, FIFO eviction of terminal records, startup sweep of orphaned directories.
- **Outer timeout:** `request timeout + 60s` safety net; the worker's own Gradle timeout remains the primary control.

## Alternatives Considered

| Option | Why rejected |
|---|---|
| `sys.path.insert` + `importlib` in-process import | Pollutes `sys.path`; couples API to the worker's flat import graph; worker crash can destabilize the API process |
| `sys.modules` pre-registration of flat module names | Import-style coupling; fragile magic that breaks silently if AL-5 import style changes |
| Restructure the worker into an importable package | Modifies established AL-5 layout; requires approval with no demonstrated need |
| Redis/Celery/queue infrastructure | No demonstrated need for single-instance, ~tens-of-seconds builds (reviewer-confirmed) |

## Consequences
- **Positive:** zero AL-5 changes; process isolation; the CLI contract survives worker relocation (Docker exec, network service) in AL-7+; honest status reporting; bounded memory and disk.
- **Negative:** subprocess spawn overhead (~100ms vs tens-of-seconds builds — negligible); result arrives only at completion (no streaming progress); requires the outer-timeout safety net; JSON parse of stdout depends on the documented worker contract (cross-checked with exit code).

## Future
AL-7: durable state/artifacts. The same CLI contract allows the worker to move behind a network or container boundary without an API rewrite.

## Testing Strategy
- Admission bounds unit-tested (`acquire`/`release`/`503` path).
- Worker output parsing tested against valid, invalid, and exit-code-conflicting outputs.
- E2E: real submission through Docker; failing-build path demonstrated.