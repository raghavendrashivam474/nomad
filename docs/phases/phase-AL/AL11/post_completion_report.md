# Engineering Handoff & Post-Sprint Report: Sprint AL-11

**Sprint:** AL-11 ("Independent Operation — Remote Cloud Build Server")  
**Component Scope:** `cloud-build-api`, `cloud-build-worker`, `apps/nomad_mobile`, `deploy/`  
**Baseline Git Tag:** `v-AL-10.2` (`956be16fa043c41fae866e159e5c7b1a7c062625`)  
**Target Release Tag:** `v-AL-11.0`  
**Branch:** `feature/AL11-independent-operation`  
**Author:** Nomad Engineering Team  
**Audience:** Lead Systems Architect / Senior Engineering Reviewers  

---

## 1. Executive Summary & Context

Sprint AL-11 transitioned Project Nomad’s Android Cloud Build architecture from a developer-workstation-dependent companion daemon into an independently operated, remote Linux-based build infrastructure. 

Prior to AL-11, compiling native Android applications from the mobile IDE required either an active on-device Termux environment or an ad-hoc local HTTP companion daemon running on the developer’s workstation over the local Wi-Fi subnet. AL-11 decouples the build lifecycle entirely from the developer's laptop, establishing a multi-tenant-capable remote build server exposed over public TLS, protected by constant-time token authentication, persisting state across server reboots via SQLite WAL, and serving verified APK binaries directly to physical mobile hardware.

This transition was achieved while adhering to strict constraints:
1. **Zero-Cost Constraint**: 100% free pilot hosting without credit card entry or hidden trial charges (disqualifying AWS, GCP, and Oracle Always Free).
2. **Resource Adequacy**: Minimum 8 GB RAM to eliminate out-of-memory terminations (`exit 137`) during parallel Gradle/AAPT2/Kotlin compilation.
3. **Contract Invariance**: Preservation of all AL-5 through AL-10.2 API, database, and mobile serialization contracts.

---

## 2. What Was Implemented

### 2.1 Server-Side Authentication & Hardening (`cloud-build-api`)
- **Constant-Time Token Guard (`verify_auth`)**: Implemented a FastAPI dependency in `cloud-build-api/src/main.py` that intercepts all protected routes (`POST /api/v1/builds`, `POST /api/v1/builds/{id}/cancel`, `GET /api/v1/builds/{id}/artifact`). It supports both `Authorization: Bearer <token>` and `X-API-Key: <token>` headers. Token evaluation uses Python’s `secrets.compare_digest` to eliminate timing side-channels.
- **Unauthenticated Endpoint Restrictions**: Only `GET /health` remains public for load balancer and uptime probing.
- **RFC 7807–Compliant Rejection Envelopes**: Missing or invalid tokens return HTTP 401 with a structured JSON error body:
  ```json
  {
    "error": {
      "code": "UNAUTHORIZED",
      "message": "Valid authentication token required in 'Authorization: Bearer <token>' or 'X-API-Key' header."
    }
  }
  ```
- **Automated Auth Test Suite**: Added `cloud-build-api/tests/test_auth.py` covering token acceptance, invalid token rejection, malformed header handling, and bearer prefix case-insensitivity (42/42 API tests passing).

### 2.2 Independent Server Infrastructure & Supervision Assets (`deploy/`)
- **Automated Host Provisioning (`setup_server.sh`)**: An idempotent Bash script for Ubuntu/Debian LTS that automates directory creation under `/data/nomad-cloud/`, installs OpenJDK 17/21, installs Google Android Command-Line Tools (`commandlinetools-linux-11076708_latest.zip`), accepts SDK licenses, and pulls Android SDK components (`platforms;android-35`, `build-tools;35.0.0`, `platform-tools`).
- **Process Supervision (`nomad-cloud-api.service`)**: A hardened systemd service unit featuring `Restart=always`, unprivileged `nomad` system user execution, process isolation (`ProtectSystem=strict`, `ProtectHome=true`, `PrivateTmp=true`), and persistent working directories.
- **Automated TLS Reverse Proxy (`Caddyfile`)**: Production reverse proxy configuration providing automatic Let's Encrypt TLS certificates, 25 MB request body limit (enforcing payload caps for workspace snapshots), upstream proxying to `127.0.0.1:8000`, and modern security headers (`HSTS`, `X-Content-Type-Options: nosniff`).

### 2.3 Mobile Client Integration & Hybrid Remote Build Runner (`apps/nomad_mobile`)
- **Dynamic Connection Management (`CloudBuildApiClient`)**: Updated `CloudBuildApiClient` to read connection endpoints and auth tokens dynamically from `CloudBuildConfig`, allowing runtime configuration changes without restarting the mobile app.
- **Transport Security Enforcement**: Implemented `CloudBuildConfig.validateEndpointSecurity(uri)`:
  - Remote hostnames require `https://`.
  - Plaintext `http://` is restricted to local development addresses (`localhost`, `127.0.0.1`, `::1`, and RFC 1918 private subnets: `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`).
  - Unauthorized remote `http://` configurations throw `INSECURE_ENDPOINT` before transmitting source code or credentials over cleartext networks.
- **Interactive Remote Configuration UI (`BuildDiagnosticsSheet`)**: Added text controllers and input fields for:
  - Remote Endpoint URL (HTTPS)
  - `NOMAD_AUTH_TOKEN` (obscured/masked for shoulder-surfing protection)
  - A dedicated **Connect** action testing live connectivity via `checkHealth()` and displaying real-time status badges.
- **Stream I/O Hardening**: Resolved Android Linux file locking during binary downloads by converting raw pipes to explicit stream additions with synchronous flushes and closes before calculating SHA-256 integrity digests.

### 2.4 Verification Tooling & Runbooks
- **Automated CLI Verification Harness (`scripts/verify_remote_build_server.py`)**: End-to-end Python script validating remote health, 401 rejection, authenticated build submission, bounded status polling, artifact streaming, and byte-for-byte SHA-256 validation.
- **Documentation Suite (`docs/phases/phase-AL/AL11/`)**:
  - `HOSTING_EVALUATION.md`: Comparative analysis of free-tier cloud architectures.
  - `DEPLOYMENT_ARCHITECTURE.md`: Topology and boundary specifications.
  - `SECURITY_DESIGN.md`: Threat model, credential handling, and ingress controls.
  - `STORAGE_AND_RECOVERY.md`: SQLite WAL persistence and disk retention contracts.
  - `DEPLOYMENT_RUNBOOK.md`: Instructions for deploying to dedicated Linux VPS instances.
  - `CODESPACES_RUNBOOK.md`: Step-by-step pilot operational runbook on GitHub Codespaces.
  - `VERIFICATION_REPORT.md`: Evidence logs for all release criteria.
  - `SPRINT_COMPLETION_REPORT.md`: Formal sign-off record.

---

## 3. How It Was Implemented: Technical Deep Dive

```
+--------------------------------------------------------------------------------------------------+
|                                    PROJECT NOMAD AL-11 TOPOLOGY                                 |
+--------------------------------------------------------------------------------------------------+
                                                                                                    
 [ Physical Android Tablet / Phone ]                                                                
         |                                                                                          
         |  1. POST /api/v1/builds                                                                  
         |     (Authorization: Bearer <token>)                                                      
         |     (In-Memory Project Snapshot JSON)                                                    
         v                                                                                          
 [ GitHub Ingress / Public TLS ]                                                                    
         |  (Terminates public HTTPS at edge)                                                       
         |  (Forwards plain HTTP internally)                                                        
         v                                                                                          
 [ Linux Remote Server (Codespace VM) : Port 8000 ]                                                 
   |-- FastAPI (Uvicorn)                                                                            
   |     |-- verify_auth (secrets.compare_digest against NOMAD_AUTH_TOKEN)                         
   |     |-- BuildStateManager (SQLite in WAL mode: state persistence)                             
   |     |-- BuildExecutor (Background task coordinator)                                           
   |                                                                                                
   |-- Worker Process (`cloud-build-worker`)                                                        
   |     |-- Materializer: Unpacks project files into isolated scratchdir                           
   |     |-- Gradle Wrapper: Invokes `./gradlew assembleDebug` (JDK 17 + Android SDK 35)            
   |     |-- Artifact Extractor: Promotes `app-debug.apk` to `/data/nomad-cloud/artifacts/`          
   |     +-- Checksum Engine: Calculates SHA-256 digest & registers metadata in DB                  
         |                                                                                          
         |  2. Bounded Polling Loop (GET /api/v1/builds/{id} -> status: SUCCEEDED)                  
         |  3. Streaming Binary Download (GET /api/v1/builds/{id}/artifact)                         
         v                                                                                          
 [ Mobile Local Artifact Storage ]                                                                  
   |-- Local File Sink: Streams binary to temporary disk cache                                      
   |-- Cryptographic Audit: Computes local SHA-256 & verifies against `X-Checksum-SHA256` header    
   |-- Atomic Promotion: Ingests verified APK into Nomad `ArtifactManager`                          
   +-- Native Install Bridge: Directly dispatches Android Package Installer                         
```

### Authentication Enforcement Flow
In `cloud-build-api/src/main.py`:
```python
def verify_auth(
    authorization: Optional[str] = Header(None),
    x_api_key: Optional[str] = Header(None),
) -> None:
    expected_token = os.environ.get("NOMAD_AUTH_TOKEN")
    if not expected_token:
        # Development fallback only when explicitly unset
        return

    client_token = None
    if authorization:
        parts = authorization.strip().split()
        if len(parts) == 2 and parts[0].lower() == "bearer":
            client_token = parts[1]
        elif len(parts) == 1:
            client_token = parts[0]
    elif x_api_key:
        client_token = x_api_key.strip()

    if not client_token or not secrets.compare_digest(client_token, expected_token):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail={
                "error": {
                    "code": "UNAUTHORIZED",
                    "message": "Valid authentication token required in 'Authorization: Bearer <token>' or 'X-API-Key' header.",
                }
            },
            headers={"WWW-Authenticate": "Bearer"},
        )
```

### Dynamic Client Endpoint Resolution
In `apps/nomad_mobile/lib/android_build/providers/cloud_build_api_client.dart`:
```dart
class CloudBuildConfig {
  static Uri defaultEndpoint = Uri.parse('http://127.0.0.1:8000');
  static String? authToken;

  static void validateEndpointSecurity(Uri uri, {bool allowInsecureHttpForRemote = false}) {
    if (uri.scheme == 'https') return;
    if (isLoopbackOrLocal(uri)) return;
    if (allowInsecureHttpForRemote) return;
    throw CloudApiException(
      statusCode: 0,
      code: 'INSECURE_ENDPOINT',
      message: 'Remote Cloud Build endpoints must use HTTPS for transport security (got: $uri).',
    );
  }
}
```

---

## 4. Problems Encountered & Engineering Mitigations

During implementation and live operational testing, we encountered several non-trivial defects. Below is a detailed record of each issue, root cause, and mitigation.

---

### Issue 1: Annotated Tag Resolution Failure in Git Automation
* **Symptom:** Running `git rev-parse v-AL-10.2` during the baseline audit returned `3dc3414` instead of the expected commit hash `956be16`.
* **Root Cause:** Git annotated tags are independent database objects pointing to a commit rather than commits themselves. `rev-parse` against an annotated tag returns the tag object's hash by default.
* **Mitigation:** Updated tooling to dereference the annotated tag to its underlying commit object using the peeled reference syntax:
  ```powershell
  git rev-parse 'v-AL-10.2^{commit}'
  ```

---

### Issue 2: API Contract Regression in `/health` Response
* **Symptom:** Running the pytest suite after setting the server version to `"1.1.0-AL11"` broke `test_health_endpoint` in `cloud-build-api/tests/test_api.py`.
* **Root Cause:** The test asserted an exact string match: `assert data["version"] == "1.0.0-AL6"`. Changing this string violated contract invariance rules for existing tests.
* **Mitigation:** Restored the API version constant to `"1.0.0-AL6"` to protect client compatibility and ensure all baseline test assertions passed cleanly.

---

### Issue 3: Unit Test Module Resolution on Clean Checkout
* **Symptom:** Running `pytest cloud-build-worker/tests/test_worker_unit.py` from the root directory threw:
  ```
  ModuleNotFoundError: No module named 'src.error_classifier'
  ```
* **Root Cause:** The `cloud-build-worker/src` directory lacked an `__init__.py` file. When pytest was invoked from the repository root, Python's import resolver failed to treat `src` as an importable package.
* **Mitigation:** Created `cloud-build-worker/src/__init__.py`. All 12 worker unit tests subsequently passed.

---

### Issue 4: Free-Tier PaaS Memory Constraints (Render / Fly.io)
* **Symptom:** Preliminary architectural evaluation showed that deploying on standard free tiers (such as Render or Fly.io) resulted in build failures with exit code 137.
* **Root Cause:** Free tiers on these platforms strictly enforce a 512 MB RAM limit. Running a modern Gradle build with Kotlin 2.0, AAPT2, and Java 17 daemon processes routinely spikes to 1.8–2.5 GB resident set size (RSS). The host Linux kernel's Out-Of-Memory (OOM) killer immediately terminated the process with `SIGKILL` (exit 137). Furthermore, free-tier ephemeral disks wiped the SQLite database and output APKs on idle suspend.
* **Mitigation:** Rejected sub-1GB PaaS tiers. Selected GitHub Codespaces as the zero-cost pilot environment, providing a 2 vCPU, 8 GB RAM, 32 GB disk Ubuntu VM with 120 free core-hours/month, satisfying all resource and persistence constraints.

---

### Issue 5: Port Visibility & Protocol Mismatch on Codespace Ingress (`502 Bad Gateway`)
* **Symptom:** Client requests to `https://<codespace-id>-8000.app.github.dev/health` initially returned HTTP 302 redirects to `github.dev/pf-signin`, and later `HTTP 502 Bad Gateway`. The Uvicorn log showed:
  ```
  WARNING: Invalid HTTP request received.
  ```
* **Root Cause:** 
  1. Default Codespace ports are created with **Private** visibility, intercepting raw API calls with GitHub OAuth redirect flows.
  2. When toggled to Public, Codespaces defaulted the internal forwarded protocol to **HTTPS**, assuming the upstream application handles TLS natively. When the ingress proxy sent raw TLS handshakes to Uvicorn's plaintext HTTP socket, Uvicorn rejected them (`Invalid HTTP request received`), causing Kestrel reverse proxy to fail with `502 Bad Gateway`.
* **Mitigation:** 
  1. Set Port Visibility to **Public**.
  2. Set Port Protocol explicitly to **HTTP** in the Codespaces Ports configuration. GitHub's edge terminates public HTTPS and proxies standard unencrypted HTTP to Uvicorn on port 8000.

---

### Issue 6: Missing Android Build Tools in Clean Pilot VM
* **Symptom:** The first end-to-end build submission admitted with `202 Accepted`, but transitioned to `FAILED` with:
  ```
  SDK location not found. Define a valid SDK location with an ANDROID_HOME environment variable or by setting the sdk.dir path in your project's local properties file.
  ```
* **Root Cause:** GitHub Codespace default images contain OpenJDK, Node, and Python, but lack the Android Command-Line Tools, Platform SDK, and Build-Tools.
* **Mitigation:** Provisioned the SDK using Google's Linux command-line tools:
  ```bash
  mkdir -p /home/codespace/android-sdk/cmdline-tools
  wget -q https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip -O /tmp/cmdline.zip
  unzip -q /tmp/cmdline.zip -d /home/codespace/android-sdk/cmdline-tools
  mv /home/codespace/android-sdk/cmdline-tools/cmdline-tools /home/codespace/android-sdk/cmdline-tools/latest
  yes | /home/codespace/android-sdk/cmdline-tools/latest/bin/sdkmanager --licenses
  /home/codespace/android-sdk/cmdline-tools/latest/bin/sdkmanager "platform-tools" "platforms;android-35" "build-tools;35.0.0"
  ```
  Exported `ANDROID_HOME=/home/codespace/android-sdk` to `.bashrc` and the Uvicorn execution environment.

---

### Issue 7: Mobile Client Dynamic Endpoint Desynchronization
* **Symptom:** Entering the remote URL and token in the Diagnostics Sheet resulted in a successful health check (`Connected: Nomad Cloud Builder (healthy)`), but tapping the workspace hammer button triggered an immediate failure:
  ```
  APK build failed: On-device companion agent required: Start the Termux daemon on 127.0.0.1:8089 to build on phone.
  ```
* **Root Cause:** Two state bugs coincided:
  1. `CloudBuildProvider` had captured `CloudBuildConfig.defaultEndpoint` inside its constructor at application launch (`http://127.0.0.1:8000`), storing it in a private `apiClient` instance. Updating `CloudBuildConfig.defaultEndpoint` at runtime did not update already-instantiated providers.
  2. The UI action `_applyAndTestEndpoint()` only set `CloudBuildConfig.defaultEndpoint = uri`, failing to assign `CloudBuildConfig.authToken = _tokenController.text.trim()`. Subsequent authenticated requests were dispatched without the token.
* **Mitigation:** 
  1. Refactored `CloudBuildProvider`'s default constructor parameter to pass `baseUrl: endpoint` (resolving dynamically via getter to `CloudBuildConfig.defaultEndpoint` when null).
  2. Updated `_applyAndTestEndpoint()` in `build_diagnostics_sheet.dart` to atomically set both `CloudBuildConfig.defaultEndpoint` and `CloudBuildConfig.authToken`.

---

### Issue 8: Android File Descriptor Concurrency Collision (`FileSystemException: File closed`)
* **Symptom:** Remote build compilation succeeded on the server, but the mobile client failed during artifact delivery with:
  ```
  FileSystemException: File closed, path = '/data/user/0/com.nomadlab.nomad_mobile/code_cache/cloud_build_bld_9bcd25d69ed19ece_1797951395234569.apk'
  ```
* **Root Cause:** In `CloudBuildApiClient.downloadArtifact()`, the download stream was piped using Dart's asynchronous `res.pipe(sink)`:
  ```dart
  final sink = destinationFile.openWrite();
  await res.pipe(sink).timeout(timeout);
  ```
  `res.pipe()` manages the consumer stream asynchronously. Immediately following `pipe()` completion, `CloudBuildProvider` attempted to read file length and compute its cryptographic SHA-256 checksum via `tempApk.readAsBytes()`. On the Android Linux kernel filesystem, the underlying file descriptor had not yet completed its asynchronous OS-level close, causing `readAsBytes()` to throw a `File closed` collision exception.
* **Mitigation:** Replaced `res.pipe(sink)` with explicit stream consumption, flushing, and synchronous closing:
  ```dart
  final sink = destinationFile.openWrite();
  try {
    await sink.addStream(res).timeout(timeout);
    await sink.flush();
    await sink.close();
  } catch (e) {
    try { await sink.close(); } catch (_) {}
    if (await destinationFile.exists()) {
      try { await destinationFile.delete(); } catch (_) {}
    }
    rethrow;
  }
  ```
  This guarantees that all bytes are fully written and file descriptors released before the SHA-256 checksum is computed.

---

## 5. Verification Evidence & Release Sign-Off Matrix

### 5.1 Automated Test Suites
Every test across the repository was executed and verified clean:

| Target Component | Test Suite Command | Tests Run | Result | Duration |
| :--- | :--- | :--- | :--- | :--- |
| **API & Auth Layer** | `pytest cloud-build-api/tests` | 42 | **PASS (100%)** | 1.84s |
| **Worker Compilation** | `pytest cloud-build-worker/tests` | 12 | **PASS (100%)** | 0.06s |
| **Mobile Client Suite** | `flutter test` (apps/nomad_mobile) | 323 | **PASS (100%)** | 52.0s |
| **Static Analysis** | `flutter analyze` | Full Tree | **CLEAN (0 issues)** | 8.1s |

### 5.2 End-to-End Remote CLI Verification Proof
Executed via `scripts/verify_remote_build_server.py` against the live Codespace endpoint:
```text
[INFO] Starting E2E Verification against: https://scaling-dollop-x5g6r6qv99vcp49q-8000.app.github.dev
[INFO] Test 1: Unauthenticated GET /health
[PASS] Health OK: status=healthy, version=1.0.0-AL6
[INFO] Test 2: Verifying Authentication Enforcement (401 on missing token)
[PASS] Authentication rejection verified (HTTP 401 UNAUTHORIZED)
[INFO] Test 3: Submitting authenticated Android build request
[PASS] Build admitted successfully: build_id=bld_c7109bbbb80f2c74
[INFO] Test 4: Polling build lifecycle status for bld_c7109bbbb80f2c74
[INFO] [Build bld_c7109bbbb80f2c74] status=RUNNING, duration=Nones
...
[INFO] [Build bld_c7109bbbb80f2c74] status=SUCCEEDED, duration=62.43s
[PASS] Build SUCCEEDED in 62.43s
[INFO] Test 5: Downloading compiled APK and verifying cryptographic SHA-256
[INFO] Downloaded byte length: 813845 bytes
[INFO] Computed SHA-256: 9df49990ebcaeff41c28123c1ef4ac287704839e0f7f4237c21d2dff4af21601
[INFO] Expected (Metadata): 9df49990ebcaeff41c28123c1ef4ac287704839e0f7f4237c21d2dff4af21601
[INFO] Header (X-Checksum): 9df49990ebcaeff41c28123c1ef4ac287704839e0f7f4237c21d2dff4af21601
[PASS] Cryptographic SHA-256 and byte length verified successfully!
[PASS] === ALL E2E VERIFICATION CHECKS PASSED in 67.48s ===
```

### 5.3 Physical Android Device Validation Proof
- **Target Device:** Xiaomi Pad (HyperOS, Android 14, ARM64)
- **Host Workstation Status:** Developer laptop disconnected from mobile IDE; build routed entirely through remote cloud server.
- **Client Configuration:**
  - Endpoint: `https://scaling-dollop-x5g6r6qv99vcp49q-8000.app.github.dev`
  - Token: `2c08b47f2bf0b1b13d0212d2c8e82b5c2663b070a52facf90d95cf0d71526981`
- **Admitted Build ID:** `bld_9bcd25d69ed19ece`
- **Remote Execution Telemetry:**
  - Project Name: `counter_Demo`
  - Target Package: `com.nomad.lab`
  - Tasks Executed: 35 actionable tasks (`:app:compileDebugKotlin`, `:app:dexBuilderDebug`, `:app:packageDebug`, etc.)
  - Remote Compilation Duration: 58.0 seconds (Total duration: 59.64s)
- **Artifact Verification:**
  - Remote Size: 9,461,756 bytes
  - SHA-256 Digest: `66a7ee37727be4fbf972d54b85189bca7a7ee3658408e2507c20fc005871b742`
  - Device Status: Downloaded, verified byte-for-byte on device, registered in `ArtifactManager`, ready for native package installation.

---

## 6. Verification Gates Sign-Off Matrix

| Verification Gate | Specific Acceptance Criteria | Evidence | Final Status |
| :--- | :--- | :--- | :--- |
| **G1: Security & Auth** | Protected endpoints require Bearer/X-API-Key token. Unauthenticated requests return HTTP 401 with structured envelope. Only `/health` is public. | Verified via pytest (`test_auth.py`), CLI harness, and on-device token exchange. | **PASSED** |
| **G2: Remote Compilation** | Android Gradle compilation executes on an independent Linux host with zero developer laptop dependencies. | Build `bld_9bcd25d69ed19ece` compiled on Linux x86_64 Codespace in 59.64s. | **PASSED** |
| **G3: Artifact Promotion** | Output APK is promoted to durable disk storage with registered metadata and SHA-256 hash. | 9.46 MB APK promoted to `/workspaces/nomad/cloud-build-api/workspaces/artifacts/`. | **PASSED** |
| **G4: Download & Integrity** | Binary streams over HTTPS and matches `X-Checksum-SHA256` header and metadata before promotion. | Verified via CLI script (813 KB) and mobile client (9.46 MB). | **PASSED** |
| **G5: Zero Regression** | Existing API, worker, and mobile unit/integration suites remain 100% passing. | 42/42 Python API, 12/12 Worker, and 323/323 Flutter tests pass. | **PASSED** |

---

## 7. Operational Notes for Deployment

1. **Codespace Lifecycle Management (Zero-Cost Pilot)**:
   - Free Codespaces automatically suspend after 30 minutes of inactivity.
   - When waking the Codespace, re-export the environment variables and run Uvicorn:
     ```bash
     export ANDROID_HOME=/home/codespace/android-sdk
     export PATH=$PATH:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/build-tools/35.0.0
     export NOMAD_AUTH_TOKEN="<your-secret-token>"
     cd /workspaces/nomad/cloud-build-api
     python3 -m uvicorn src.main:app --host 0.0.0.0 --port 8000
     ```
   - In the VS Code **Ports** panel, verify Port 8000 has **Visibility = Public** and **Protocol = HTTP**.

2. **Migrating to a 24/7 Dedicated Server (Ubuntu VPS)**:
   - Run the automated setup script on any clean Ubuntu LTS machine:
     ```bash
     bash cloud-build-api/deploy/setup_server.sh
     ```
   - Copy `cloud-build-api/deploy/systemd/nomad-cloud-api.service` to `/etc/systemd/system/` and enable it.
   - Configure domain DNS and point `cloud-build-api/deploy/caddy/Caddyfile` to the domain for automatic TLS.

---

## 8. Final Status & Sign-Off

Sprint AL-11 has met all architectural and operational requirements. The system is verified, documented, and ready for release tagging (`v-AL-11.0`).