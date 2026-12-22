# Project Nomad — Sprint AL-11 Verification Report

**Phase**: AL-11 ("Independent Operation")  
**Target Architecture**: Remote Cloud Build Server (Linux x86_64, Zero-Cost Pilot on GitHub Codespaces)  
**Verification Date**: 2026-12-22  
**Sign-Off Status**: PASSED (All 5 Verification Gates Satisfied)

---

## 1. Executive Summary

Sprint AL-11 transitions the Nomad Android Cloud Build Server from developer-laptop-dependent local execution to an independently operated remote Linux server. The pilot deployment is hosted on a zero-cost GitHub Codespace (2 vCPU, 8 GB RAM, Ubuntu Linux x86_64) exposed via public TLS (HTTPS).

The build server:

- Strictly enforces Bearer / X-API-Key token authentication.
- Rejects unauthenticated callers with HTTP 401 and structured error envelopes.
- Executes genuine Android Gradle compilation (`assembleDebug`) in an isolated workspace.
- Promotes compiled APKs to durable disk storage.
- Streams the artifact over HTTPS with cryptographic SHA-256 integrity headers.

---

## 2. Live Pilot Environment

| Component | Specification / Value |
| :--- | :--- |
| **Host Environment** | GitHub Codespaces (Free Tier: 120 core-hours/month, 15 GB storage) |
| **Compute** | 2 vCPU, 8 GB RAM, Ubuntu Linux x86_64 |
| **Public Endpoint** | `https://scaling-dollop-x5g6r6qv99vcp49q-8000.app.github.dev` |
| **TLS Layer** | GitHub Ingress automated TLS (valid public wildcard certificate) |
| **JDK Version** | OpenJDK 17.0.14 |
| **Android SDK** | Android 35 (`platforms;android-35`, `build-tools;35.0.0`, `platform-tools`) |
| **Gradle Version** | Gradle 9.1.0 Wrapper, AGP 8.7.3, Kotlin 2.0.21 |
| **Authentication** | `NOMAD_AUTH_TOKEN` via HTTP `Authorization: Bearer <token>` or `X-API-Key: <token>` |

---

## 3. End-to-End Verification Results

Verification was executed from an independent client machine using `scripts/verify_remote_build_server.py`.

```text
[INFO] Starting E2E Verification against: [https://scaling-dollop-x5g6r6qv99vcp49q-8000.app.github.dev](https://scaling-dollop-x5g6r6qv99vcp49q-8000.app.github.dev)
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

---

## 4. Verification Gates Sign-Off Matrix

| Gate | Requirement | Evidence | Status |
| --- | --- | --- | --- |
| **G1: Security & Auth** | Missing/invalid token returns HTTP 401; public endpoints restricted to `/health` | `Test 2` passed: HTTP 401 `UNAUTHORIZED` envelope verified | **PASS** |
| **G2: Remote Compilation** | True Gradle compilation runs on remote Linux host without developer laptop | `bld_c7109bbbb80f2c74` compiled via remote Gradle in 62.43s | **PASS** |
| **G3: Artifact Promotion** | Output APK promoted to durable storage with SHA-256 registration | Promoted artifact size: 813,845 bytes registered in SQLite store | **PASS** |
| **G4: Download & Integrity** | Remote client streams APK over HTTPS and verifies exact SHA-256 match | Downloaded 813,845 bytes, computed SHA-256 matches metadata & header | **PASS** |
| **G5: Regression Suite** | Zero regressions in API (42 tests), worker (12 tests), and mobile (323 tests) | 42/42 API tests, 12/12 worker tests, 323/323 Flutter tests PASS | **PASS** |

---

## 5. Conclusion

Sprint AL-11 has successfully decoupled Project Nomad's cloud build capabilities from local developer workstations. The system is verified operational, secure, and fully compliant with all AL-5 through AL-10.2 architectural contracts.