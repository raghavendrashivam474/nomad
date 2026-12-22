# AL-11 Storage Architecture & Restart Recovery Specification

> **Sprint**: AL-11 — Independent Operation  
> **Status**: APPROVED  
> **ADR Alignment**: `ADR-006` (Persistence) & `ADR-007` (Recovery)

---

## 1. Storage Durability Guarantees

- **Persistent SQLite Metadata:**
  - Resides at `/data/nomad-cloud/database/nomad_builds.db`.
  - Enabled with `PRAGMA journal_mode=WAL;` and `PRAGMA synchronous=NORMAL;`.
  - Thread-safe reader/writer concurrency with read-your-own-writes consistency.
- **Durable Binary Storage:**
  - Harvested `.apk` files are promoted to `/data/nomad-cloud/artifacts/<build_id>/<filename>`.
  - Only promoted upon successful SHA-256 digest recalculation and non-zero size verification.
  - Preserved across API and OS restarts.
- **Ephemeral Scratch Isolation:**
  - Workspaces (`/tmp/nomad-builds/<build_id>/`) and staging output directories (`/tmp/nomad-outputs/<build_id>/`) are ephemeral and isolated.
  - Cleared automatically after build execution or upon server reboot.

---

## 2. Boot-Time Crash Recovery & Reconciliation Protocol

When `nomad-cloud-api.service` boots up:

1. **Interrupted Job Recovery:**
   - Queries `builds` table for any records left in `ACCEPTED` or `RUNNING` status from a prior crash or reboot.
   - Atomically updates their status to `FAILED` with error message: `"Server restarted during build execution"`.
2. **Disk Reconciliation:**
   - Queries `artifacts` table for all records marked `AVAILABLE`.
   - Checks if the physical `.apk` file exists on disk.
   - If missing, updates status to `MISSING` so API returns `HTTP 404 ARTIFACT_MISSING` rather than an unhandled `500` error.
3. **Janitor Expiration Sweep:**
   - Prunes expired files where `now >= expires_timestamp` and updates status to `EXPIRED` (`HTTP 410`).