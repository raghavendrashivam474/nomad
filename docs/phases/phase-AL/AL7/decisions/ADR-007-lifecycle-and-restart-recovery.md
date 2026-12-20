# ADR-007: Artifact Lifecycle State Machine & Restart Recovery

## Status
Accepted

## Context
In AL-6, artifact state was modeled as an implicit boolean flag (`artifact_expired`) paired with ad-hoc filesystem checks (`os.path.isfile`). There was no structured state machine to capture missing files, deleted artifacts, or interrupted builds when the process terminated abnormally during compilation.

AL-7 requires explicit answers to lifecycle status, deterministic responses for all artifact conditions, and crash-consistent restart recovery.

## Decision
1. **Explicit Artifact Lifecycle States**:
   We define a formal lifecycle state enum for build artifacts:
   - `AVAILABLE`: Artifact file physically exists in durable storage, integrity checksum verified, within TTL. HTTP 200 binary download allowed.
   - `EXPIRED`: Artifact TTL exceeded. Physical file pruned by janitor. Record preserved. HTTP 410 Gone returned.
   - `MISSING`: Metadata exists and indicates successful build, but the physical file is absent from disk. HTTP 404 Artifact Missing returned with server integrity alert logged.
   - `DELETED`: Artifact explicitly purged or evicted from storage. HTTP 410 Gone / 404 returned.

2. **Atomic Artifact Promotion Workflow**:
   To prevent incomplete or corrupted artifacts from ever being retrievable:
   1. Worker completes compilation and writes APK to output staging.
   2. Worker verifies non-zero byte size and calculates SHA-256 checksum.
   3. `BuildExecutor` moves/copies the APK to durable storage (`workspaces/artifacts/<build_id>/`).
   4. `BuildExecutor` re-verifies file integrity (SHA-256 matches worker calculation).
   5. Only upon successful verification, artifact metadata is recorded in SQLite with status `AVAILABLE` and `expires_at = now + TTL`.
   6. If any step fails, temporary files are scrubbed, build is marked `FAILED`, and no artifact is registered.

3. **Restart Recovery & Reconciliation Protocol**:
   When the FastAPI API boots up:
   - **Interrupted Job Recovery**: Query SQLite for any builds left in `ACCEPTED` or `RUNNING` status from a previous abnormal shutdown. Atomically mark them as `FAILED` with error `Server restarted during build execution` and record `finished_at`.
   - **Artifact Disk Re-conciliation**: Query active `AVAILABLE` artifacts and verify disk existence. If a file is missing on disk, update status to `MISSING`.
   - **Startup Sweep Safety**: The startup sweep cleans ONLY ephemeral scratch workspaces (`workspaces/scratch/`) and unindexed temporary files, strictly preserving valid `workspaces/artifacts/` files.
   - **Expired Sweep**: Immediately invoke janitor logic to prune any artifacts whose TTL expired while the server was down.

## Consequences
### Positive
- Strict integrity guarantee: partial or unverified APKs are never retrievable.
- Predictable and standard HTTP status codes: 200 (OK), 404 (Not Found / Missing), 409 (Not Succeeded), 410 (Expired/Gone).
- Server restart leaves zero zombie jobs or corrupt states.

### Negative / Trade-offs
- Slight filesystem overhead for atomic copy/promotion and verification before database commit (negligible for typical APK sizes of 2MB–50MB).
