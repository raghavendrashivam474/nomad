# Milestone AL-8 Completion Report
## Nomad Mobile App ↔ Cloud Build API Integration

| | |
|---|---|
| **Phase** | AL — Autonomous/Local Toolchain Extensions |
| **Milestone** | AL-8: Nomad Mobile App Integration |
| **Branch** | `feature/AL8-mobile-cloud-build-integration` |
| **Baseline** | `v-AL-7` (`df9d882`) |
| **Audience** | Senior Engineering Review |
| **Status** | Complete — Ready for Merge Review |

---

## 1. Executive Summary

AL-8 connected the Nomad Mobile application to the Cloud Build API that was locked in AL-7. A user can now open a project in the mobile app, explicitly request a remote Android APK build, and receive a cryptographically verified artifact stored in the existing `ArtifactManager`, ready for ADB installation or diagnostics export.

The defining constraint of this milestone was **extension over replacement**: the cloud build capability was implemented as a new implementation of the existing `BuildProvider` abstraction, wired through the existing `BuildOrchestrator` and `AndroidBuildController`, rather than as a parallel build path. Zero protected files were modified, zero existing tests were weakened or deleted, and zero new external dependencies were added to the mobile app.

**Verification evidence:** 45/45 Flutter tests passing (17 new, 28 pre-existing baseline preserved), 35/35 Cloud Build API pytest regressions passing, `flutter analyze` clean with 0 warnings / 0 errors.

---

## 2. What Was Implemented

### 2.1 Cloud Build API Client (`cloud_build_api_client.dart`) — *new*

A thin, testable HTTP client speaking the AL-7 API contract:

- `GET /health` — service liveness probe.
- `POST /api/v1/builds` — build job submission, returning the `build_id`.
- `GET /api/v1/builds/{build_id}` — lifecycle polling (`ACCEPTED` → `RUNNING` → `SUCCEEDED` / `FAILED` / `CANCELLED`).
- `GET /api/v1/builds/{build_id}/artifact` — streamed binary download with extraction of the `X-Checksum-SHA256` response header.

**How:** implemented against pure `dart:io` `HttpClient` — deliberately avoiding the `http` package so the milestone introduces **no new dependencies**. All server error envelopes (422 validation, 404/410 artifact expiry, 503 unavailability) are parsed into a structured `CloudApiException` carrying the HTTP status, server message, and offending field, so the UI can present honest diagnostics rather than generic failures.

### 2.2 Cloud Build Provider (`cloud_build_provider.dart`) — *new*

A full implementation of the existing `BuildProvider` interface — this is the core of the milestone. It orchestrates five stages:

1. **In-memory project snapshotting.** Project files are read directly from the SQLite-backed `WorkspaceRepository` and `FileContentRepository`, base64-encoded, and embedded in the JSON build request. **No temporary project archive is ever written to device flash** — this avoids both I/O latency and flash wear on mobile hardware.
2. **Submission** via the API client.
3. **Bounded lifecycle polling** at 2-second intervals with a configurable overall timeout (default 10 minutes), and tolerance for up to 5 *consecutive* transient network drops before declaring failure — enough to ride out a flaky Wi-Fi handoff without masking genuine outages.
4. **Cryptographic verification.** After download, the provider computes the SHA-256 digest of the received bytes on-device (using the already-present `package:crypto`) and compares it against the server's `X-Checksum-SHA256` header. Mismatch, missing header, size mismatch, or empty payload all result in immediate rejection — the corrupted file is deleted and an integrity exception is raised. **Nothing unverified ever reaches `ArtifactManager`.**
5. **Atomic persistence and cleanup.** Verified artifacts are committed through the existing `ArtifactManager.storeArtifact()`, and all temporary staging files are deleted in `finally` blocks on every path — success, failure, and cancellation alike.

### 2.3 Orchestrator & Controller Integration — *extension of existing code*

- `BuildRequest` gained an **optional** `targetProviderType` field.
- `BuildOrchestrator` gained `selectOptimalProvider([BuildProviderType? targetType])`: when a target is explicitly requested, only that provider is eligible — and if it is unavailable, the orchestrator **fails honestly with full diagnostics**. There is no silent fallback from cloud to local/Termux, in either direction.
- `AndroidBuildController.startBuild()` was extended with an optional named parameter; all existing call sites behave identically.

### 2.4 UX Integration — *extension of existing code*

- `app_shell.dart` / `workspace_view.dart`: `CloudBuildProvider` is constructed and injected at the existing composition roots.
- The build trigger now presents a bottom-sheet modal with three explicit targets — **Cloud Builder**, **On-Device Companion (Termux)**, **Local Host** — so provider selection is always a deliberate user act.
- Progress reporting is **honest phase reporting** (`ACCEPTED`, `RUNNING`, verifying, storing) — the server does not emit percentage progress, and per the constraints we do not fabricate it.

### 2.5 Documentation

`AL8_ARCHITECTURE_AUDIT.md`, `AL8_COMPLETION_REPORT.md`, `AL8_MOBILE_INTEGRATION_GUIDE.md` (operational runbook: network matrix for emulator `10.0.2.2`, physical-LAN, desktop loopback; error/troubleshooting matrix), and `AL8_SPRINT_SUMMARY.md`.

---

## 3. Problems Encountered and How They Were Mitigated

### 3.1 Existing test regression: orchestrator error-string contract

**Problem.** While extending `build_orchestrator.dart`, the fallback error message in `UnavailableFallbackProvider` was inadvertently reworded (`...or start the cloud/companion builder.` instead of the original `...or start the companion agent.`). The pre-existing `companion_and_orchestrator_integration_test.dart` asserted exact substring matching on that message and failed.

**Mitigation.** Rather than editing the test to match the new string — which would have violated the "never weaken existing assertions" rule and would have silently changed a user-facing diagnostic contract — we restored the exact original string in the provider. The test passed unmodified. **Lesson:** existing tests asserting on message text are themselves part of the API contract; treat them as such.

### 3.2 Test authored against an assumed `nomad_core` API

**Problem.** `cloud_build_provider_test.dart` initially constructed `FileNode(isFolder: false, modifiedAt: ...)`, but the real `nomad_core` model requires `type: FileNodeType.file` and `updatedAt: DateTime`. Compilation failure.

**Mitigation.** Per the agreed debugging protocol, we ran a small number of focused inspections (capped at five) to read the actual model definition, then fixed the test surgically — no refactors, no changes to `nomad_core` (a protected package). **Lesson:** write tests against the inspected source of truth, not from memory of a similar model.

### 3.3 Workspace path assumption broke scripted delivery

**Problem.** Early PowerShell delivery blocks assumed a hardcoded workspace root (`nomad-workspace`), while the actual clone lived at `C:\Users\ragha\nomad-mf0\nomad`, producing `Join-Path` null-binding errors. A separate block failed on a `Write-Host` call specifying `ForegroundColor` twice on one line.

**Mitigation.** All scripts were re-anchored to `$repoDir = (Get-Location).Path` and the malformed statements corrected. This is why every block in this sprint began with an explicit working-directory assertion.

### 3.4 Tooling flakiness: `flutter analyze` terminated with exit -1

**Problem.** During the final verification block, the combined *analyze + commit* script was terminated (`exit -1`) — a long-running analyzer invocation inside the same block as git staging made the failure mode opaque and risked leaving the milestone uncommitted.

**Mitigation.** We decoupled concerns: analysis was re-run standalone (confirming only two unused-import warnings), the imports were removed in a minimal follow-up block, and the commit was executed independently of any long-running tool invocation. Final state: `flutter analyze` → **0 issues**, commit `cd87c53` landed cleanly. **Lesson:** never chain a long-running toolchain command and a commit in the same unattended block.

### 3.5 Design-level risks addressed proactively

- **Flash wear / disk pollution on mobile** → fully in-memory packaging from SQLite; no ZIP staging on the device.
- **Corrupted artifact trust** → strict SHA-256 verification against the server header *before* `ArtifactManager` commit; a missing checksum header is treated as a failure, not a pass.
- **Silent cross-provider fallback** (explicitly prohibited) → deterministic selection policy; an unreachable cloud builder surfaces an honest error, it never quietly becomes a Termux build.
- **Phantom progress UX** → phase-based status only, since the AL-7 server does not report compile percentage.

---

## 4. Verification Evidence

```
Cloud Build API regression (pytest)     35/35 PASS   (3.76s, zero regressions)
Mobile test suite (flutter test)        45/45 PASS
  ├─ cloud_build_api_client_test          8/8  (new)
  ├─ cloud_build_provider_test            6/6  (new)
  ├─ cloud_orchestrator_integration_test  2/2  (new)
  ├─ al8_end_to_end_verification_test     1/1  (new — full phone→cloud→poll→
  │                                            download→verify→ArtifactManager flow)
  └─ pre-existing baseline               28/28 (preserved, unmodified)
flutter analyze                          0 warnings / 0 errors
Protected-component audit (git diff      0 violations — android_build_service,
  vs v-AL-7)                                     project_materializer, companion/local
                                                 providers, nomad_core, cloud-build-api/src
                                                 all byte-identical
```

---

## 5. Known Limitations & Honest Caveats

1. **The Cloud Build API is unauthenticated** — suitable for local/LAN development only. It must not be exposed beyond a trusted network without an auth milestone.
2. **No percentage progress** — by design (server limitation), not an oversight.
3. **E2E verification is loopback-based** — the full pipeline is proven against a local `HttpServer`; a physical-device-over-LAN smoke test is recommended before merge as a final sanity check.
4. **Non-blocking upstream warnings** — the AL-7 pytest suite emits Starlette/httpx deprecation warnings; flagged for the API owners, no action taken in AL-8 scope.

---

## 6. Recommendations / Next Steps

1. Merge review of `feature/AL8-mobile-cloud-build-integration` (7 commits, see `AL8_SPRINT_SUMMARY.md` for the full log).
2. One physical-device LAN smoke test (configure endpoint to workstation IP) prior to merge.
3. Candidate follow-up milestone: authentication + TLS for the Cloud Build API, and optionally server-reported progress if the executor can be instrumented.

---

**Bottom line:** AL-8 delivers the full remote-build pipeline — snapshot, submit, poll, download, verify, store, install — as a first-class citizen of the existing build architecture, with integrity guarantees at every trust boundary and zero regressions in the local and Termux paths.