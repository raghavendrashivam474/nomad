# AL-8 Architecture Audit: Nomad Mobile Cloud Build Integration
**Phase:** Phase AL (Cloud Build System)  
**Milestone:** AL-8  
**Status:** Approved for Implementation  
**Auditor:** Junior Engineering Lead  
**Repository Baseline:** `v-AL-7` (Commit: `df9d882`)

---

## 1. Executive Summary & Objective

The objective of **AL-8** is to connect the existing Flutter mobile application (`apps/nomad_mobile`) to the existing, durable Nomad Cloud Build API (`cloud-build-api`) developed and locked in AL-6/AL-7.

This integration delivers an end-to-end mobile workflow:
1. The user requests an Android APK build from within Nomad Mobile.
2. Nomad Mobile queries project nodes from SQLite, extracts the file manifest, and submits an HTTP `POST /api/v1/builds` request.
3. Nomad Mobile polls `GET /api/v1/builds/{build_id}` through lifecycle states (`ACCEPTED` → `RUNNING` → `SUCCEEDED`).
4. Upon `SUCCEEDED`, Nomad Mobile streams the compiled APK via `GET /api/v1/builds/{build_id}/artifact`.
5. The client computes the local SHA-256 digest and verifies it against the server-supplied `X-Checksum-SHA256` HTTP response header and metadata.
6. Upon verified integrity, the artifact is committed to disk via the existing `ArtifactManager`.
7. The user is notified and can inspect diagnostics or proceed to installation handoff.

---

## 2. Current Architecture Audit Findings

### 2.1 Provider Architecture (`apps/nomad_mobile/lib/android_build/providers/`)
* **`BuildProvider` interface:** Defines `Future<BuildCapabilities> getCapabilities()`, `Future<BuildResult> build(BuildRequest request)`, and `void cancel()`.
* **`BuildProviderType` enum:** Already contains `BuildProviderType.remoteRunner` alongside `hostLocal` and `onDeviceCompanion`.
* **`BuildOrchestrator`:** Loops over a `List<BuildProvider>` and selects the first provider where `capabilities.isAvailable == true`.
* **Selection Policy Gap Identified:** If `CloudBuildProvider` is registered in `BuildOrchestrator`, but the cloud endpoint is unreachable, the default `selectOptimalProvider()` would fall through to the next provider (e.g. `LocalHostBuildProvider` or `CompanionBuildProvider`).
  * *Policy Enforcement for AL-8:* Per the brief, **silent fallback is strictly prohibited**. We must provide deterministic provider selection or a documented explicit preference mode.
* **Reference Implementation:** `CompanionBuildProvider` (`companion_build_provider.dart`) serves as a production-grade reference. It already handles snapshotting SQLite files, HTTP polling, SHA-256 verification, and `ArtifactManager.storeArtifact()`. `CloudBuildProvider` will cleanly mirror this pattern against the AL-7 API contract.

### 2.2 Controller & UI Lifecycle (`apps/nomad_mobile/lib/android_build/`)
* **`AndroidBuildController`:** Manages `BuildPhase` transitions (`idle`, `preparing`, `building`, `cancelling`, `success`, `failure`, `timeout`, `cancelled`).
* **`updateProgress(String message)`:** Already exists on `AndroidBuildController` and notifies UI listeners.
* **Success Contract:** After `provider.build()` completes with `BuildStatus.success`, `AndroidBuildController` calls `artifactManager.getLatestArtifact(projectId)`. Therefore, the provider **must** store the APK via `ArtifactManager` before returning `BuildResult.success`.
* **Cancellation:** `AndroidBuildController.cancelBuild()` calls `provider.cancel()`. In `CompanionBuildProvider`, `cancel()` sets `_isCancelled = true` and fires a background cancellation request. `CloudBuildProvider` will follow this exact behavior.

### 2.3 Project File Extraction Path
* In Nomad, project files are stored in SQLite via `WorkspaceRepository` and `FileContentRepository`.
* `ProjectMaterializer` builds relative path hierarchies by walking `node.parentId` up to the root.
* `CompanionBuildProvider._snapshotProjectFiles()` already contains a clean, non-disk-materializing in-memory walker that reads file contents directly from `contentRepository.readFile(projectId, node.id)` and returns `Map<String, String>` with forward-slash relative paths.
* **Cloud Compatibility:** The Cloud Build API expects `files: Dict[str, str]` with relative paths (e.g. `app/src/main/AndroidManifest.xml`). The in-memory walker is directly compatible and prevents wasteful disk I/O.

### 2.4 Cloud API Contract Summary (`cloud-build-api/`)
* **Base Endpoints:**
  * `GET /health` → Returns API and worker status (`HealthResponse`).
  * `POST /api/v1/builds` → Accepts `BuildRequest`, returns `HTTP 202` with `BuildAcceptedResponse(build_id, status="ACCEPTED", poll_url)`.
  * `GET /api/v1/builds/{build_id}` → Returns `BuildStatusResponse` with current state (`ACCEPTED`, `RUNNING`, `SUCCEEDED`, `FAILED`), duration, error details, and embedded `artifact: ArtifactMetadata`.
  * `GET /api/v1/builds/{build_id}/artifact` → Streams binary APK with `X-Checksum-SHA256` header. Returns `404` (not found), `409` (not succeeded), `410` (expired), `422` (validation error), `503` (capacity reached).
* **Validation Rules:**
  * `project_name`: `^[A-Za-z0-9_-]+$` (length 1–100).
  * `package_name`: Valid Android package regex (length 3–150).
  * `version_code`: positive integer.
  * `files`: maximum 200 files, maximum 5MB per file, no absolute paths, no drive letters, no `..` traversal segments.
  * `timeout_seconds`: 10 to 900 seconds (default 300).

### 2.5 Existing Dependencies Audit (`pubspec.yaml`)
* `crypto: ^3.0.3` is **already installed** in `nomad_mobile`. SHA-256 verification requires **no new packages**.
* `path: ^1.9.0` is **already installed**.
* Network communication in `CompanionBuildProvider` uses core `dart:io` `HttpClient`.
* **Decision:** We will use `dart:io` `HttpClient` for `CloudBuildApiClient` to maintain zero external networking dependency bloat and match existing subsystem conventions.

---

## 3. Composition Roots & Wiring Findings

Two composition roots construct `BuildOrchestrator` and `AndroidBuildController`:
1. **`apps/nomad_mobile/lib/app/app_shell.dart` (`_selectProject`)**:
   Constructs `ProjectMaterializer`, `ArtifactManager`, `AndroidBuildService`, `CompanionBuildProvider`, `BuildOrchestrator`, and `AndroidBuildController`.
2. **`apps/nomad_mobile/lib/ui/workspace_view.dart` (`initState`)**:
   Fallback instantiation when `widget.buildController == null`.

Both composition roots instantiate `ArtifactManager()` with the default directory (`<system_temp>/nomad_builds`).

---

## 4. Proposed AL-8 Integration Architecture

```text
[ Nomad Mobile App ]
      │
      ▼
AndroidBuildController
      │
      ▼
BuildOrchestrator (or explicit CloudBuildProvider selection)
      │
      ▼
CloudBuildProvider (implements BuildProvider)
      ├── Project Snapshotter (WorkspaceRepository + FileContentRepository)
      ├── CloudBuildApiClient (dart:io HttpClient)
      │         │ HTTP POST /api/v1/builds
      │         │ HTTP GET  /api/v1/builds/{id} (poll loop)
      │         │ HTTP GET  /api/v1/builds/{id}/artifact
      │         ▼
      │   [ Cloud Build API (FastAPI - AL-7) ]
      │         │ Subprocess Worker
      │         ▼
      │   [ Android Gradle Compilation ]
      │
      ├── SHA-256 Verifier (crypto package)
      └── ArtifactManager.storeArtifact() (Local APK Persistence)

```

## 5. Architectural Decision: Deterministic Provider Selection (ADR-008 Candidate)

### Context & Problem

`BuildOrchestrator.selectOptimalProvider()` currently returns the first available provider in registration order. If `CloudBuildProvider` is added to the list and its remote server is down, the orchestrator would silently fall through to `LocalHostBuildProvider` or `CompanionBuildProvider`. This violates AL-8 Section 6.4: *"A cloud connection failure must not silently start a local build."*

### Smallest Viable Solution

* Add an optional `preferredProviderType` or `targetProviderType` to `BuildRequest` (or `BuildOrchestrator`).
* If `request.targetProviderType` is specified, `BuildOrchestrator` probes only that provider type (or returns an honest failure if that specific provider is unavailable/unreachable).
* If no target is specified, existing behavior remains 100% backward-compatible.
* UI allows explicit selection of Cloud Build vs. Local Companion.

## 6. Target Files to Create / Modify

| Action | Path | Description |
| --- | --- | --- |
| Create | `apps/nomad_mobile/lib/android_build/providers/cloud_build_api_client.dart` | Low-level HTTP client for AL-7 API endpoints |
| Create | `apps/nomad_mobile/lib/android_build/providers/cloud_build_provider.dart` | `BuildProvider` implementation for remote builds |
| Create | `apps/nomad_mobile/test/android_build/providers/cloud_build_api_client_test.dart` | Unit tests with mock HTTP server |
| Create | `apps/nomad_mobile/test/android_build/providers/cloud_build_provider_test.dart` | Provider lifecycle, polling, error & timeout tests |
| Modify | `apps/nomad_mobile/lib/android_build/providers/build_provider.dart` | Add optional `targetProviderType` to `BuildRequest` |
| Modify | `apps/nomad_mobile/lib/android_build/providers/build_orchestrator.dart` | Enforce targeted provider policy without silent fallback |
| Modify | `apps/nomad_mobile/lib/app/app_shell.dart` | Wire `CloudBuildProvider` into the composition root |
| Modify | `apps/nomad_mobile/lib/ui/workspace_view.dart` | Wire `CloudBuildProvider` into the fallback composition root |

## 7. Audit Sign-Off

* Current build execution flow: Understood and mapped.
* Cloud API contracts: Fully confirmed against AL-7 implementation.
* Integration points: Identified with zero architectural collisions.
* Protected components: All strict protection rules respected.
* Next Work Package: **AL-8.1 — Cloud API Client**.