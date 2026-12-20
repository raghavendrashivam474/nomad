# Milestone AL-8: Mobile Cloud Build Integration Guide & Operational Runbook

**Phase:** AL (Autonomous/Local Toolchain Extensions)  
**Milestone:** AL-8 (Nomad Mobile App Integration)  
**Component:** `apps/nomad_mobile` <-> `cloud-build-api`  

---

## 1. System Architecture & Interaction Flow

```text
+--------------------------------------------------------------------------------+
| Nomad Mobile Application (Flutter)                                             |
|                                                                                |
| [ WorkspaceView / AppShell ]                                                   |
|        │                                                                       |
|        ▼ (explicit targetProviderType: remoteRunner)                           |
| [ AndroidBuildController ]                                                     |
|        │                                                                       |
|        ▼                                                                       |
| [ BuildOrchestrator ]                                                          |
|        │                                                                       |
|        ▼ (deterministic policy — NO silent fallback)                           |
| [ CloudBuildProvider ]                                                         |
|   ├── 1. Snapshot SQLite files in-memory via WorkspaceRepository               |
|   ├── 2. Encode source files to Base64 in BuildRequest payload                 |
|   ├── 3. Submit build job via CloudBuildApiClient                              |
|   │         │                                                                  |
|   │         │  HTTP POST /api/v1/builds                                        |
|   │         │  ──────────────────────────────────────────► [ Cloud Build API ] |
|   │         │                                                      │           |
|   │         │  HTTP 201 Created (build_id, status: ACCEPTED)       │ Task      |
|   │         │  ◄──────────────────────────────────────────         ▼           |
|   │         │                                              [ Docker Worker ]   |
|   │         │  HTTP GET /api/v1/builds/{build_id}          (Gradle sandbox)    |
|   │         │  ──────────────────────────────────────────►         │           |
|   │         │  HTTP 200 (status: RUNNING / SUCCEEDED)              │ writes    |
|   │         │  ◄──────────────────────────────────────────         ▼           |
|   │         │                                              [ Artifact Store ]  |
|   │         │  HTTP GET /api/v1/builds/{build_id}/artifact         │           |
|   │         │  ──────────────────────────────────────────►         │           |
|   │         │  HTTP 200 Stream + X-Checksum-SHA256                 │           |
|   │         │  ◄───────────────────────────────────────────────────┘           |
|   │                                                                            |
|   ├── 4. Verify downloaded binary on-device via SHA-256 checksum               |
|   ├── 5. Atomic commit to ArtifactManager.storeArtifact()                      |
|   └── 6. Guaranteed temp-file cleanup in all paths (success/failure)           |
|        │                                                                       |
|        ▼                                                                       |
| [ Artifact Presentation / AdbService Installation / Diagnostics Sheet ]        |
+--------------------------------------------------------------------------------+

```

---

## 2. Network Routing & Configuration Matrix

The Cloud Build API is an unauthenticated development service designed for local workstation and private network use.

| Environment | Endpoint URL | Description |
| --- | --- | --- |
| **Android Emulator** | `http://10.0.2.2:8000` | Standard Android emulator alias to host workstation loopback. |
| **Physical Android Device (LAN)** | `http://<WORKSTATION_IP>:8000` | Workstation IP on shared Wi-Fi/Ethernet (e.g. `http://192.168.1.150:8000`). |
| **Desktop Linux/macOS/Windows** | `http://127.0.0.1:8000` | Loopback address for desktop Flutter builds. |
| **Termux Companion (On-Device)** | `http://127.0.0.1:8089` | Independent on-device builder (untouched, legacy companion path). |

### Configuring the Remote Runner Endpoint

The endpoint can be passed to `CloudBuildProvider` / `CloudBuildApiClient` during composition root assembly:

```dart
final cloudApiClient = CloudBuildApiClient(
  baseUrl: '[http://10.0.2.2:8000](http://10.0.2.2:8000)', // or workstation LAN IP
  client: HttpClient(),
);

final cloudProvider = CloudBuildProvider(
  client: cloudApiClient,
  workspaceRepo: workspaceRepository,
  fileContentRepo: fileContentRepository,
  artifactManager: artifactManager,
  pollInterval: const Duration(seconds: 2),
  buildTimeout: const Duration(minutes: 10),
);

```

---

## 3. In-Memory Project Packaging Protocol

To eliminate disk I/O bottlenecks and preserve flash memory lifespan on mobile devices:

* `CloudBuildProvider` reads the project file tree directly from `WorkspaceRepository.getFiles()`.
* Binary files are loaded from `FileContentRepository` and base64-encoded.
* UTF-8 source files are directly included as text.
* The JSON payload is streamed to `POST /api/v1/builds`.
* Zero temporary ZIP or project files are written to device flash during submission.

---

## 4. Polling & Fault-Tolerant Lifecycle Protocol

* **Polling Interval:** Every 2.0 seconds via `GET /api/v1/builds/{build_id}`.
* **Maximum Build Duration:** Defaults to 10 minutes.
* **Transient Network Tolerance:** Up to 5 consecutive connection drops (socket reset, transient timeout) are absorbed during polling before failing the build.
* **Terminal States:**
* `SUCCEEDED`: Initiates artifact retrieval.
* `FAILED`: Parses the server error log envelope and reports compilation failure with full diagnostics.
* `CANCELLED`: Aborts polling gracefully.



---

## 5. Cryptographic Checksum Verification Contract

Before committing any downloaded binary to `ArtifactManager`:

1. `CloudBuildApiClient.downloadArtifact()` reads the `X-Checksum-SHA256` HTTP response header.
2. The incoming byte stream is saved to a scoped temporary file.
3. `CloudBuildProvider` computes the SHA-256 digest of the downloaded file using `package:crypto`.
4. **If computed hash != server header hash:**
* The corrupted download is immediately deleted.
* An `ArtifactIntegrityException` is raised.
* Zero corrupted files are ever committed to `ArtifactManager`.


5. **On hash match:**
* The file is atomically registered into `ArtifactManager.storeArtifact()`.
* The temporary staging file is deleted in a `finally` block.



---

## 6. Error & Troubleshooting Matrix

| Symptom / HTTP Code | Root Cause | Mobile Handling & User Diagnostics |
| --- | --- | --- |
| **`SocketException` / `503`** | Cloud Build API server is stopped or unreachable. | `BuildOrchestrator` fails honestly; displays endpoint connectivity diagnostics. Zero silent fallback to Termux. |
| **HTTP `422` Unprocessable** | Invalid package name, path traversal attempt, or oversized payload. | Parsed structured error envelope; identifies offending file or parameter in UI. |
| **HTTP `404` / `410` Gone** | Artifact expired after server TTL or build record was purged. | Notifies user that the artifact expired and prompts to re-trigger build. |
| **Checksum Mismatch** | Network packet corruption or proxy truncation during download. | Download rejected; error log displays expected vs received SHA-256 hashes. |
| **Build Timeout** | Complex Gradle compilation exceeded configured timeout limit. | Lifecycle poller cancels request and reports build timeout with elapsed seconds. |

---

## 7. Developer Verification Runbook

To verify the integration locally:

```powershell
# 1. Run Cloud Build API server (Terminal 1)
cd cloud-build-api
pytest tests/ -v

# 2. Run Mobile Android Build test suite (Terminal 2)
cd apps/nomad_mobile
flutter test test/android_build/

# 3. Static Analysis
flutter analyze lib/android_build/ lib/app/

```