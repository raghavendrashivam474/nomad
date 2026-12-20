# AL-9 Defect Register & Resolution History

**Milestone:** AL-9 (Reliability, Real-Device Validation & Product Readiness)  
**Branch:** `feature/AL9-reliability-device-validation`  
**Base Commit:** `b9870385321a45a5df42b665d702aecb41736807` (`v-AL-8`)  
**Status:** All Defects Successfully Resolved & Verified (100% Green Test Suite)  

---

## Executive Summary

During the AL-9 milestone, Nomad transitioned from simulated multi-package unit testing to real-device physical hardware validation (Android phone and tablet over local area network). This rigorous verification exposed six integration, host-compatibility, networking, and UI composition defects. Every defect was root-caused, surgically resolved without architectural churn, and verified with end-to-end hardware validation and multi-package regression test suites (365/365 total tests passing).

---

## Defect Inventory

| Defect ID | Severity | Category | Component | Status |
| :--- | :--- | :--- | :--- | :--- |
| **DEF-01** | Critical | Android OS / Networking | `apps/nomad_mobile/.../AndroidManifest.xml` | Resolved |
| **DEF-02** | High | UI Wiring / Build Pipeline | `app_shell.dart`, `workspace_view.dart` | Resolved |
| **DEF-03** | Critical | Host Worker / Subprocess | `cloud-build-worker/src/worker.py` | Resolved |
| **DEF-04** | High | API Configuration / Logging | `cloud-build-api/src/main.py`, `worker.py` | Resolved |
| **DEF-05** | Medium | API State / Diagnostics UX | `cloud-build-api/src/executor.py` | Resolved |
| **DEF-06** | Medium | Dart API Compatibility / Tests | `build_diagnostics_sheet.dart` | Resolved |

---

## Detailed Defect Reports & Resolution Analysis

### [DEF-01] Cleartext HTTP Traffic Blocked on Android 9+ for Local LAN Cloud Build

- **Severity:** Critical
- **Category:** Android OS / Networking & Security Policy
- **Component:** `apps/nomad_mobile/android/app/src/main/AndroidManifest.xml`
- **Observed Symptoms:**  
  When testing Cloud Build connectivity from a physical Android tablet to the PC host build server over local Wi-Fi (`http://172.16.37.102:8000`), the connection failed immediately with:
  ```text
  SocketException: OS Error: Cleartext HTTP traffic to 172.16.37.102 not permitted, errno = 1

```

* **Root Cause:**
Beginning in Android 9 (API level 28), cleartext (unencrypted HTTP) network traffic is disabled by default via Android Network Security Configuration. Since the local Cloud Build API server runs as a local HTTP service during development and LAN companion workflows, the Android runtime rejected all outgoing socket connections before leaving the device.
* **Investigation & Debugging:**
1. Validated that the PC build server was listening on `0.0.0.0:8000` and reachable via tablet browser.
2. Confirmed that HTTP requests initiated from inside the Flutter engine were intercepted by the Android platform socket policy.


* **Surgical Correction:**
Added `android:usesCleartextTraffic="true"` to the `<application>` manifest node in `apps/nomad_mobile/android/app/src/main/AndroidManifest.xml`.
* **Validation & Regression:**
Rebuilt the debug APK, redeployed to physical tablet, and verified that both `GET /health` and `POST /api/v1/builds` succeeded over local LAN.

---

### [DEF-02] CloudBuildProvider Omitted from BuildOrchestrator Instantiations

* **Severity:** High
* **Category:** Pipeline / UI Composition
* **Component:** `apps/nomad_mobile/lib/app/app_shell.dart`, `apps/nomad_mobile/lib/ui/workspace_view.dart`
* **Observed Symptoms:**
Despite the Cloud Build API being healthy and reachable, tapping "Build Android APK" in the workspace UI resulted in an immediate error toast:
```text
No on-device or cloud build provider available

```


* **Root Cause:**
Milestone AL-8 implemented and tested `CloudBuildProvider` in isolation with mock clients, but the production UI composition in `AppShell` and `WorkspaceView` instantiated `BuildOrchestrator` with hardcoded lists containing only `LocalHostBuildProvider` and `CompanionBuildProvider`.
* **Investigation & Debugging:**
Inspected `_initBuildOrchestrator` in `workspace_view.dart` and `app_shell.dart`. Both files lacked `CloudBuildProvider` in their provider chains.
* **Surgical Correction:**
1. Added `CloudBuildConfig` static configuration holder to `cloud_build_provider.dart` to allow runtime configuration of the active LAN endpoint.
2. Injected `CloudBuildProvider()` into the provider lists in both `app_shell.dart` and `workspace_view.dart`.


* **Validation & Regression:**
Ran `flutter test test/android_build/` (45/45 tests passing) and confirmed that build dispatching on physical hardware routed directly to the cloud builder.

---

### [DEF-03] Subprocess [WinError 2] in `worker.py` when Invoking `gradlew.bat` on Windows

* **Severity:** Critical
* **Category:** Host Worker / Windows Subprocess Compatibility
* **Component:** `cloud-build-worker/src/worker.py`
* **Observed Symptoms:**
When the cloud build worker materialized a submitted project and attempted to compile it, the job failed instantly with:
```text
Unexpected build worker error: [WinError 2] The system cannot find the file specified

```


* **Root Cause:**
On Windows, `gradlew.bat` is a Windows batch script, not a direct PE binary executable. Python's `subprocess.run(["gradlew.bat", ...], shell=False)` uses Windows API `CreateProcessW`, which cannot execute `.bat` files without invoking the `cmd.exe` command interpreter.
* **Investigation & Debugging:**
1. Verified that `gradlew.bat` was present and executable in the materialized build directory.
2. Identified that invoking `["gradlew.bat"]` directly fails under standard Python Windows subprocess execution when `shell=False`.


* **Surgical Correction:**
In `worker.py`, introduced a platform-aware command construction:
```python
if os.name == "nt":
    cmd = ["cmd.exe", "/c", gradle_bin, "--no-daemon", "assembleDebug"]
else:
    cmd = [gradle_bin, "--no-daemon", "assembleDebug"]

```


* **Validation & Regression:**
Executed `pytest cloud-build-worker/tests/` (11/11 passing). Triggered real device build `bld_00abb5483019bad3`, which compiled successfully to completion in 84.0s.

---

### [DEF-04] Incorrect Default `WRAPPER_DIR` Path in API & Character Log Rendering

* **Severity:** High
* **Category:** API / Worker Template Pathing & Log Structure
* **Component:** `cloud-build-api/src/main.py`, `cloud-build-worker/src/worker.py`
* **Observed Symptoms:**
* The worker reported `'gradlew.bat' is not recognized as an internal or external command`.
* The mobile build diagnostics sheet rendered log output vertically, one single character per line.


* **Root Cause:**
* `cloud-build-api/src/main.py` defaulted `WRAPPER_DIR` to `cloud-build-worker/wrapper`, whereas the actual template directory in the repository was `cloud-build-worker/templates/gradle_wrapper`.
* `worker.py` returned `log_tail` as a single multi-line string (`"\n".join(lines)`) instead of `List[str]`. When the API's log sanitizer processed it as an iterable, it iterated over individual characters.


* **Surgical Correction:**
* Updated default `WRAPPER_DIR` in `main.py` to `cloud-build-worker/templates/gradle_wrapper`.
* Updated `worker.py` to return `log_tail` as a true `List[str]`.


* **Validation & Regression:**
Verified with `pytest cloud-build-api/tests/` (35/35 passing) and `pytest cloud-build-worker/tests/` (11/11 passing).

---

### [DEF-05] Build Log Tail Not Propagated to State Store on Successful Builds

* **Severity:** Medium
* **Category:** API / Logging & Diagnostics UX
* **Component:** `cloud-build-api/src/executor.py`
* **Observed Symptoms:**
On the physical tablet, successful cloud builds downloaded the APK correctly, but the Build Diagnostics Sheet output window displayed:
```text
(No build output recorded)

```


* **Root Cause:**
In `cloud-build-api/src/executor.py`, `BuildExecutor._execute_job` extracted and sanitized `result.get("log_tail", [])` only within failure and exception handlers. In the `SUCCEEDED` branch, `log_tail` remained unassigned (`[]`).
* **Surgical Correction:**
Added `log_tail = _sanitize_log_lines(result.get("log_tail", []))` in the `SUCCEEDED` execution branch before updating the build state record in the store.
* **Validation & Regression:**
Verified with API integration tests and confirmed that `GET /api/v1/builds/{id}` includes the full Gradle output log on success.

---

### [DEF-06] Dart Method Name Mismatch & Missing Test Keys in Diagnostics Sheet

* **Severity:** Medium
* **Category:** Mobile UI / Dart Compilation & Test Suite Protection
* **Component:** `apps/nomad_mobile/lib/ui/android/build_diagnostics_sheet.dart`
* **Observed Symptoms:**
Flutter test suite reported compilation failure:
```text
Error: The method 'getHealth' isn't defined for the type 'CloudBuildApiClient'.

```


* **Root Cause:**
During UI enhancement of the Cloud Build endpoint configuration card, `build_diagnostics_sheet.dart` invoked `client.getHealth()` instead of the standard client method `client.checkHealth(timeout: ...)`.
* **Surgical Correction:**
* Updated method call to `client.checkHealth(timeout: const Duration(seconds: 4))`.
* Preserved all required widget keys (`close_diagnostics_button`, `build_log_text`, `build_log_scroll_view`, `install_btn_*`) for test suite fidelity.


* **Validation & Regression:**
Executed full `flutter test` suite across `apps/nomad_mobile` — all 299 tests passed (100% green).