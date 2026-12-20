# ADR-006: Artifact Storage & Local Persistence Layer

## Status
Accepted

## Context
In AL-6, build records and artifact references were stored exclusively in memory via an `OrderedDict` in `BuildStateManager`. Consequently:
1. When the FastAPI server restarts, all build history and artifact metadata are lost immediately, returning HTTP 404 for existing builds.
2. The AL-6 `startup_sweep()` indiscriminately wiped the `workspaces/outputs/` directory on boot, destroying valid, unexpired binary artifacts.
3. Artifacts were stored directly in disposable output directories rather than a distinct, governed storage root.

AL-7 requires artifact persistence and recovery across server restarts while maintaining Nomad's lightweight, mobile-first, and zero-overhead principles. Introducing external database engines (PostgreSQL, MySQL) or distributed cache/object storage (Redis, MinIO, S3) violates the architectural boundary and non-goals of AL-7.

## Decision
1. **Metadata Store**: We use the Python standard library `sqlite3` module to persist build records and artifact metadata in a local embedded database (`workspaces/nomad_builds.db`).
   - Zero external runtime or package dependencies.
   - ACID-compliant transactions with `WAL` (Write-Ahead Logging) mode for concurrent reader/writer safety.
   - Synchronous, deterministic disk writes on state transitions.
2. **Durable Artifact Storage Root**:
   - Establish a dedicated directory root: `cloud-build-api/workspaces/artifacts/<build_id>/`.
   - Separate from ephemeral worker scratch workspaces (`workspaces/scratch/<build_id>/`) and temporary output staging (`workspaces/outputs/<build_id>/`).
3. **Storage Boundary & Retention**:
   - Physical APK files reside under `workspaces/artifacts/<build_id>/<filename>`.
   - Deletion and expiration are coordinated via the database and safe filesystem operations.

## Consequences
### Positive
- Build records and artifact metadata survive process restarts deterministically.
- No external services, daemons, or docker containers required for local persistence.
- High performance, sub-millisecond query latency.
- Full thread-safety when wrapped in a connection-per-thread or lock-synchronized repository abstraction.

### Negative / Trade-offs
- Single-node embedded storage (by design for AL-7). Multi-node distributed clustering is out of scope.
- Database file must be protected from direct uncoordinated file-locking by external tools.

## Alternatives Considered
1. **JSON file per build (`workspaces/records/<build_id>.json`)**: Rejected due to risk of partial writes during crashes, inefficient range queries for expiration janitor, and lack of atomic multi-record updates.
2. **PostgreSQL / Redis**: Rejected per AL-7 non-goals — unnecessary operational complexity and external infrastructure dependencies for single-node deployment.
