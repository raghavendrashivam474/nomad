# Post-Completion Engineering Report: Milestone MS-AL13.1
**Subsystem:** Android Build Subsystem & Distributed Execution Engine  
**Milestone:** MS-AL13.1 — Local Windows Build Server Connectivity Hardening & Dynamic Environment Switching  
**Parent Milestone:** AL-13 (Build Environment Orchestration)  
**Author:** Staff Mobile Systems & Infrastructure Engineer  
**Audience:** Lead Systems Architect / Principal Engineering Review  
**Date:** December 24, 2026  
**Status:** **CLOSED / PRODUCTION READY (All Verification Gates Passed)**  
**Baseline Git Commit:** `0cea0a4` (tag: `v-AL-13`)  

---

## 1. Executive Summary & Architectural Scope

Milestone **MS-AL13.1** was commissioned to resolve the operational and architectural limitations of running the Nomad Mobile build toolchain across local local-area networks (LAN), specifically targeting Windows host workstations running the Python FastAPI compilation worker (`cloud-build-api`) on physical hardware.

Prior to MS-AL13.1, the Nomad Mobile application lacked a hardened, zero-restart mechanism to dynamically toggle between execution environments (GitHub Codespaces Remote Runner, Local Windows Workstation, On-Device Termux Companion, and Workstation Host). Furthermore, local connectivity suffered from hardcoded localhost assumptions (`127.0.0.1`), socket probe flakiness, premature task execution timeouts, unencrypted credential exposure risks, and layout instability across Android tablet master-detail split views.

### Architectural Invariants Enforced
1. **GitHub Codespaces Pipeline Invariance:** The existing remote build pipeline (`CloudBuildProvider`, `CloudBuildConfig`, endpoint URL, and authentication tokens) was declared an immutable boundary. MS-AL13.1 was strictly prohibited from mutating or destabilizing this pipeline.
2. **Zero Silent Fallback:** If a developer manually selects an environment (e.g., Local Windows Server) and that environment is down, degraded, or misconfigured, the build **must fail honestly and explicitly**. Silent fallback to Codespaces or any other provider is strictly prohibited to prevent unexpected billing, data leakage, or build target ambiguity.
3. **Zero-Restart Reactive Lifecycle:** Environment switching must occur instantaneously in-memory without restarting the Flutter engine, reloading the shell, or discarding the open workspace or active editor tabs.
4. **Initiation-Time Request Snapshotting:** Build execution provider binding is snapshot at the exact millisecond `AndroidBuildController.startBuild()` is invoked. Mid-flight environment toggles apply exclusively to subsequent builds, completely isolating running jobs.
5. **Side-Effect-Free Health & Diagnostic Probes:** Diagnostics services must never create orphaned build records, allocate temporary directories, or initiate unmanaged Gradle processes on host daemons.

---

## 2. What Was Implemented

The implementation encompassed eight core deliverables (D1–D8), spanning host infrastructure scripts, mobile data architecture, reactive state management, network diagnostics, and mobile UI components:

```
┌──────────────────────────────────────────────────────────────────────────────────┐
│                                   Nomad Mobile                                   │
│                                                                                  │
│  ┌───────────────────────┐   ┌────────────────────────┐   ┌───────────────────┐  │
│  │     WorkspaceView     │   │BuildDiagnosticsSheet   │   │BuildEnvironment   │  │
│  │ (Compact ActionChip)  │   │  (5-Stage Diagnostics) │   │     Selector      │  │
│  └───────────┬───────────┘   └───────────┬────────────┘   └─────────┬─────────┘  │
│              │                           │                          │            │
│              ▼                           ▼                          ▼            │
│  ┌────────────────────────────────────────────────────────────────────────────┐  │
│  │                 BuildEnvironmentState (ChangeNotifier)                     │  │
│  │         - Active Provider: BuildProviderType (in-memory)                   │  │
│  │         - Synchronous SQLite Await Before Notification                     │  │
│  └──────────────────────┬─────────────────────────────────────────────────────┘  │
│                         │                                                        │
│                         ▼                                                        │
│  ┌──────────────────────────────────────────────────┐                            │
│  │              AndroidBuildController              │                            │
│  │  - Snapshots targetProviderType at startBuild()  │                            │
│  │  - Routes to BuildOrchestrator                   │                            │
│  └──────────────────────┬───────────────────────────┘                            │
│                         │                                                        │
│         ┌───────────────┴───────────────┐                                        │
│         ▼                               ▼                                        │
│  ┌─────────────────────────┐     ┌──────────────────────────┐                    │
│  │   CloudBuildProvider    │     │ LocalBuildServerProvider │                    │
│  │  (Isolated Codespaces)  │     │ (Clamped 60s - 1800s)    │                    │
│  └─────────────────────────┘     └──────────────┬───────────┘                    │
│                                                 │                                │
└─────────────────────────────────────────────────┼────────────────────────────────┘
                                                  │ HTTP (LAN: 172.16.36.230:8000)
                                                  ▼
                         ┌─────────────────────────────────────────────────┐
                         │              Windows Build Host                 │
                         │   - Bound to 0.0.0.0:8000 (Firewall Scoped)     │
                         │   - Python FastAPI Daemon (cloud-build-api)     │
                         │   - Side-Effect-Free GET Probe Verification     │
                         └─────────────────────────────────────────────────┘
```

### Deliverable Breakdown

#### D1: LAN Architecture & Configuration Guide (`LOCAL_SERVER_SETUP.md`)
- Detailed documentation of physical LAN topology, interface routing, loopback pitfalls (`127.0.0.1` vs `0.0.0.0` vs physical IP `172.16.36.230`), Windows Defender Firewall rules scoping to Private network profiles, and `.env.local` token injection.

#### D2: Configuration Domain Model & Secure Credential Layer
- **`LocalBuildServerConfig` (`apps/nomad_mobile/lib/android_build/providers/local_build_server_config.dart`)**: Immutable domain configuration entity handling URI parsing, scheme/host validation, and default timeouts (300 seconds).
- **`LocalServerSecureStorage` (`apps/nomad_mobile/lib/data/repositories/local_server_secure_storage.dart`)**: Hardware-backed token storage utilizing Android Keystore / iOS Keychain via `flutter_secure_storage`. Plaintext token leakage to disk or SQLite is completely prevented.
- **`BuildSettingsRepository` Extensions**: Persists non-sensitive connection parameters (`local_build_server_url`, `local_build_server_timeout`, `selected_build_environment`) inside the existing SQLite key-value table `build_environment_settings` without requiring database schema migration.

#### D3: 5-Stage Side-Effect-Free Diagnostics Engine (`LocalServerDiagnosticsService`)
- Provides deterministic diagnostic results across five sequential stages:
  1. **Stage 1: Configuration Validation** (URL parsing, scheme enforcement `http://`/`https://`, host format, port validity).
  2. **Stage 2: Network Reachability** (Raw TCP socket connection probe via `Socket.connect` with a strict 5-second connection timeout).
  3. **Stage 3: Server Health** (HTTP GET against `/health` verifying API responsiveness).
  4. **Stage 4: Side-Effect-Free Authentication Probe** (HTTP GET against `/api/v1/builds/bld_probe_nonexistent_0000`. HTTP 404 confirms the authorization header was accepted and the server verified authorization before checking build existence. HTTP 401/403 flags an invalid token. Zero compilation jobs are created).
  5. **Stage 5: Daemon Capabilities** (Inspects `/health` payload confirming Gradle, Java, and Android SDK tooling presence).

#### D4: Actionable UI & Responsive Workspace Integration
- **`BuildDiagnosticsSheet`**: Interactive bottom sheet displaying live check states, stage latency, detailed HTTP status codes, error categorization, and actionable remediation steps.
- **`BuildEnvironmentSelector`**: Dedicated environment management card allowing one-tap switching across available backends with visual badges (`healthy`, `unhealthy`, `checking`, `unknown`).
- **`WorkspaceView` Quick-Switch Pill**: Top `AppBar` compact `ActionChip` dynamically rendering active provider status (`Codespaces`, `Local Windows`, `Companion`, `Host Local`), wired directly to a modal selection sheet. Designed with `VisualDensity.compact`, `MaterialTapTargetSize.shrinkWrap`, and a constrained height to guarantee zero layout overflow on narrow tablet master panes.

#### D5: Windows Server Production Launcher (`scripts/windows/start_local_build_server.ps1`)
- Automated host initialization script that:
  - Enumerates active network adapters and extracts the physical LAN IPv4 address (`172.16.36.230`).
  - Generates a cryptographically strong random token into untracked `cloud-build-api/.env.local`.
  - Configures an inbound Windows Advanced Firewall rule for TCP 8000 scoped to Private profiles.
  - Launches Uvicorn binding `0.0.0.0:8000`.
  - Runs self-diagnostics verification probes before handing control to the user.

#### D6: Reactive State & Controller Execution Decoupling
- **`BuildEnvironmentState` (`apps/nomad_mobile/lib/android_build/providers/build_environment_state.dart`)**: Lightweight `ChangeNotifier` holding the active in-memory provider selection. Implements strict synchronous SQLite persistence awaiting before state mutation and notification.
- **`LocalBuildServerProvider`**: Concrete implementation of `BuildProvider` owning an isolated instance of `CloudBuildApiClient`. Implements build timeouts clamped to `[60, 1800]` seconds.
- **`AndroidBuildController.startBuild` Hardening**: Snapshots the target provider at initiation:
  ```dart
  final targetProvider = targetProviderType ?? environmentState?.activeProvider ?? BuildProviderType.codespaces;
  ```

#### D7: Automated Verification Suite (20 Milestone Tests, 422 Full Suite Tests)
- Implemented comprehensive automated tests covering:
  - 5-stage diagnostics execution and error mapping (`local_server_diagnostics_service_test.dart`).
  - Provider isolation and credential protection (`local_server_isolation_test.dart`).
  - Provider build/cancel contracts and timeout enforcement (`local_build_server_provider_test.dart`).
  - 7 end-to-end dynamic switching lifecycle scenarios (`dynamic_environment_switching_test.dart`).

---

## 3. How It Was Implemented (Technical Architecture & Mechanics)

### 3.1 Synchronous Persistence Before In-Memory State Mutation
To prevent race conditions where a user toggles an environment and immediately hits the build button before an asynchronous write completes, `BuildEnvironmentState` coordinates with `BuildSettingsRepository` sequentially:

```dart
Future<void> selectEnvironment(BuildProviderType type) async {
  if (_activeProvider == type) return;
  
  // 1. Await disk persistence first
  await _repository.saveSelectedEnvironment(type);
  
  // 2. Mutate in-memory state
  _activeProvider = type;
  
  // 3. Notify UI listeners
  notifyListeners();
}
```

### 3.2 Side-Effect-Free Authentication Verification
Probing authentication against build systems often introduces unwanted state mutations. Calling `POST /api/v1/builds` triggers a compilation task and writes an orphaned record to SQLite. 

MS-AL13.1 solved this by exploiting the endpoint's authorization middleware hierarchy. A `GET` request is issued against a deterministic dummy build ID:
```
GET /api/v1/builds/bld_probe_nonexistent_0000
Authorization: Bearer <TOKEN>
```
1. **Middleware Layer:** Verifies the `Authorization` header. If missing or invalid, it returns `HTTP 401 Unauthorized` or `HTTP 403 Forbidden`.
2. **Router/Handler Layer:** If the token is valid, execution proceeds to the database lookup. Because `bld_probe_nonexistent_0000` does not exist, it returns `HTTP 404 Not Found`.
3. **Diagnostics Interpretation:** `HTTP 404` is interpreted as a **successful authentication check**, confirming credentials without allocating host disk space, triggering Gradle daemons, or spawning background threads.

### 3.3 Dynamic Timeout Clamping
Early testing revealed that default HTTP client timeouts (30 seconds) caused builds to fail when host Gradle executions took longer than a minute. In `LocalBuildServerProvider`, the request timeout is clamped to a safe operational window:

```dart
final userTimeout = await _settingsRepository.getLocalServerTimeout();
final safeTimeout = userTimeout.clamp(60, 1800); // Between 1 and 30 minutes
```
Simultaneously, `BuildSettingsRepository.getLocalServerTimeout()` was updated to return a 300-second (5-minute) default fallback if no explicit value has been saved in SQLite.

---

## 4. Problems Encountered, Root Cause Analysis & Mitigations

During the execution of MS-AL13.1, a total of 15 technical defects/incidents were encountered. Each was captured in the Defect Register and Incident RCA Ledger, diagnosed to its root cause, and resolved surgically:

### Defect Analysis Ledger (DEF-001 through DEF-015)

| ID | Component | Severity | Root Cause | Impact | Surgical Mitigation | Status |
|:---|:---|:---|:---|:---|:---|:---|
| **DEF-001** | `BuildSettingsRepository` | Blocker | PowerShell multiline string single quote unescaping truncated line 138 into `return int.tryParse(value ?? ') ?? 30;`. | Dart analyzer and compilation failure. | Corrected string escaping to `value ?? ''` using UTF-8 verbatim write. | **CLOSED** |
| **DEF-002** | `LocalBuildServerProvider` | Blocker | Prototype implementation referenced speculative API names (`progress`, `buildLog`, `getProjectTree`). | Class failed to satisfy `BuildProvider` interface. | Aligned constructor, `build()`, `cancel()`, and artifact delivery strictly to production `BuildProvider` signatures. | **CLOSED** |
| **DEF-003** | `BuildSettingsRepository` | Blocker | Unescaped PowerShell variable `${AppDatabase.columnEnvKey}` inside double quotes resolved to an empty string, yielding `where: ' = ?'`. | SQLite runtime syntax error: `DatabaseException: near "=": syntax error`. | Replaced SQL query arguments with explicit string literals `'key = ?'` and `'key IN (?, ?)'`. | **CLOSED** |
| **DEF-004** | `AppShell` | Blocker | Prototype progress callback attempted to set undefined variable `_buildStatusMessage`. | Flutter analyzer error during APK compilation. | Replaced ad-hoc setter with `_buildController?.updateProgress(status)` matching established architecture. | **CLOSED** |
| **DEF-005** | `BuildEnvironmentState` | Major | File placed in `lib/data/state/` with invalid relative import paths to `../android_build/providers/`. | Broken imports broke project compilation. | Moved file to `lib/android_build/providers/build_environment_state.dart` with valid relative import paths. | **CLOSED** |
| **DEF-006** | `AppShell` | Blocker | `_environmentState` initialized directly in class body referencing `this._buildSettingsRepository` before `initState()`. | `implicit_this_reference_in_initializer` compilation error. | Converted to `late final _environmentState`, instantiated inside `initState()`, and removed erroneous parameter from `EditorView`. | **CLOSED** |
| **DEF-007** | `AppShell` | Minor | `_environmentState` marked as an unused private field by analyzer. | Linter warning on clean analysis check. | Passed `environmentState: _environmentState` into `AndroidBuildController` constructor. | **CLOSED** |
| **DEF-008** | `WorkspaceView` | Blocker | File missing `build_provider.dart` import; modal method `_openEnvironmentSwitcher` left unreferenced. | Analyzer failures: `Undefined name 'BuildProviderType'` and unused function warning. | Added required import and connected `ActionChip` in `AppBar.actions` wired to `_openEnvironmentSwitcher`. | **CLOSED** |
| **DEF-009** | Diagnostics Test Harness | Major | Flutter's test runner installs a mock `HttpOverrides` by default that intercepts raw TCP loopback socket connections and returns HTTP 400. | Diagnostics unit tests failed against ephemeral in-memory mock HTTP servers. | Added `HttpOverrides.global = null;` in test fixture `setUp()` to restore native loopback communication. | **CLOSED** |
| **DEF-010** | `AndroidBuildController` / Test Suite | Blocker | Controller omitted active environment fallback in `startBuild()`; switching test authored against speculative class signatures. | Builds failed to route to active environment; test suite failed to compile. | Updated `startBuild()` to snapshot `targetProviderType ?? environmentState?.activeProvider`; aligned test strictly to production class contracts. | **CLOSED** |
| **DEF-011** | `WorkspaceView` UI | Minor | Tablet master-pane width (~280px) overflowed by ~12px when rendering top bar actions alongside project title. | Yellow/black striped overflow error rendered on physical Android tablet. | Re-styled `ActionChip` and `IconButton`s with `VisualDensity.compact`, `shrinkWrap`, and constrained 28x28 hit-boxes. | **CLOSED** |
| **DEF-012** | Timeout Hardening | Blocker | `getLocalServerTimeout()` defaulted to 30s; host server added 60s outer grace window ($30+60=90\text{s}$) and terminated Gradle before completion. | Local build cancelled after exactly 90 seconds on physical tablet. | Increased default timeout to 300 seconds (5 mins) and clamped provider range to `[60, 1800]` seconds. | **CLOSED** |
| **DEF-013** | Targeted Refactoring Script | Blocker | Automated script matched first `actions: [` occurrence (`_showCreateDialog`) rather than `AppBar.actions`, and failed `InsertRange` on untyped `Object[]`. | Dialog action buttons disappeared; PowerShell script crashed. | Restored dialog actions from Git baseline; scoped replacement after `Widget build(BuildContext context)` and typed array as `[string[]]`. | **CLOSED** |
| **DEF-014** | Integration Test Suite | Minor | `BuildOrchestrator` updated provider display name to `Cloud Build API (Codespaces)`; legacy test checked for `Cloud Build API`. | Test assertion failure during full suite verification. | Updated test expectation in `cloud_orchestrator_integration_test.dart:158` to match disambiguated provider name. | **CLOSED** |
| **DEF-015** | UI Test Suite | Minor | `build_environment_selector_test.dart` expected exactly 2 unavailable widgets, but adding `localServer` as a 4th provider produced 3. | Test failure on widget count expectation during full suite verification. | Updated test assertion from `findsNWidgets(2)` to `findsNWidgets(3)` to reflect 4-provider enumeration. | **CLOSED** |

---

## 5. Verification & Test Metrics

Verification was performed across three distinct testing tiers: milestone unit testing, full-suite automated regression testing, and real physical hardware execution.

### 5.1 Automated Milestone Test Suite (20/20 Passing)
Four dedicated test suites validate the implementation in isolation:
1. **`local_server_diagnostics_service_test.dart` (5 tests):**
   - Validates URL parsing, invalid port detection, and scheme validation.
   - Validates TCP socket reachability failure handling.
   - Validates HTTP 200 `/health` success parsing.
   - Validates side-effect-free HTTP 404 auth probe handling (valid token).
   - Validates HTTP 401 auth probe failure handling (invalid token).
2. **`local_build_server_provider_test.dart` (4 tests):**
   - Validates provider capabilities reporting.
   - Validates build submission payload construction.
   - Validates timeout clamping logic (`[60, 1800]`s).
   - Validates build cancellation routing.
3. **`local_server_isolation_test.dart` (4 tests):**
   - Proves `LocalBuildServerProvider` mutations do not alter `CloudBuildConfig.defaultEndpoint`.
   - Proves `LocalBuildServerProvider` mutations do not alter `CloudBuildConfig.authToken`.
   - Confirms local tokens are stored in `FlutterSecureStorage` and excluded from SQLite.
   - Proves zero silent fallback: explicit requests to an offline local server fail honestly.
4. **`dynamic_environment_switching_test.dart` (7 tests):**
   - **Scenario 1:** Initial load defaults to Codespaces when SQLite is unseeded.
   - **Scenario 2:** Toggling to Local Windows Server updates SQLite and active state.
   - **Scenario 3:** Toggling to Companion updates SQLite and active state.
   - **Scenario 4:** Toggling to Host Local updates SQLite and active state.
   - **Scenario 5:** Mid-flight switch isolation: an in-progress build retains its initiation provider snapshot.
   - **Scenario 6:** Subsequent build execution correctly routes to the newly selected provider.
   - **Scenario 7:** Unreachable selected provider fails cleanly without falling back.

### 5.2 Full Application Regression Test Suite (422/422 Passing)
The entire test suite across all subsystems (`activity`, `android_build`, `branding`, `data`, `editor`, `server`, `terminal`, `ui`, `web`) was executed:
```
01:18 +422: All tests passed!
```
Zero regressions were introduced across existing mobile functionality.

### 5.3 Static Code Analysis
```
Analyzing nomad_mobile...
No issues found! (ran in 9.8s)
```
Zero errors, zero warnings, and zero linter hints across the entire codebase.

### 5.4 Physical Android Tablet Hardware Validation
- **Device:** Android Tablet (Physical Hardware) running Android 14 over 5 GHz Wi-Fi.
- **Host Server:** Windows Workstation running `start_local_build_server.ps1` at `172.16.36.230:8000`.
- **Observations:**
  - **Layout:** Master-detail split view renders the `ActionChip` quick-switch pill cleanly with zero layout overflow stripes.
  - **Diagnostics:** 5-stage diagnostics execute in ~140ms, returning green checks across all stages.
  - **Dynamic Switching:** Toggling between Codespaces and Local Windows takes effect immediately without shell reloads.
  - **Build Execution:** Compilation executed past the previous 90-second failure mark, completing Gradle assembly successfully and transferring the output APK (`app-debug.apk`, 176,969,925 bytes) to the tablet.
  - **Failure Handling:** Terminating the Python daemon resulted in immediate, honest failure with actionable diagnostics; no fallback to Codespaces occurred.

---

## 6. Architectural Invariants Preserved & Hardened

1. **Isolation of Protected Cloud Pipeline:** The GitHub Codespaces build pipeline remains bit-for-bit decoupled. Static configuration (`CloudBuildConfig`) was neither referenced nor modified by any new class.
2. **Deterministic Security Model:** Tokens for local servers are isolated in platform secure hardware (`Android Keystore`), preventing token compromise via plain SQLite database inspections or application backups.
3. **Robust Timeout Architecture:** The previous brittle 30-second default timeout that triggered host process termination at 90 seconds was eliminated. A robust 300-second baseline with runtime clamping ensures complex Android Gradle compilations complete reliably.

---

## 7. Final Deliverables & Artifact Ledger

| Deliverable Artifact | Path | Status |
|:---|:---|:---|
| **Architecture Decision Record** | `docs/phases/phase-AL/MS-AL13.1/ADR-008-local-build-server-connectivity.md` | **ACCEPTED** |
| **Defect Register (15/15 Closed)** | `docs/phases/phase-AL/MS-AL13.1/DEFECT_REGISTER.md` | **VERIFIED** |
| **Incident RCA Ledger (15/15 Resolved)**| `docs/phases/phase-AL/MS-AL13.1/INCIDENT_RCA_LEDGER.md` | **VERIFIED** |
| **Setup & Runbook Guide** | `docs/phases/phase-AL/MS-AL13.1/LOCAL_SERVER_SETUP.md` | **COMPLETE** |
| **Implementation Report** | `docs/phases/phase-AL/MS-AL13.1/IMPLEMENTATION_REPORT.md` | **COMPLETE** |
| **Verification Report** | `docs/phases/phase-AL/MS-AL13.1/VERIFICATION_REPORT.md` | **COMPLETE** |
| **Sprint Completion Report** | `docs/phases/phase-AL/MS-AL13.1/SPRINT_COMPLETION_REPORT.md` | **COMPLETE** |
| **Post-Completion Report** | `docs/phases/phase-AL/MS-AL13.1/post_completion_report.md` | **COMPLETE** |
| **Windows Server Launcher** | `scripts/windows/start_local_build_server.ps1` | **TESTED** |
| **Compiled Debug APK** | `apps/nomad_mobile/build/app/outputs/flutter-apk/app-debug.apk` | **VALIDATED** |

---

## 8. Conclusion & Sign-Off

Milestone **MS-AL13.1** has achieved all primary and secondary engineering objectives. The local Windows build server is fully hardened, securely authenticated, and integrated into Nomad Mobile via a reactive, zero-restart switching architecture. All automated tests (422/422) pass cleanly, static analysis is spotless, and physical device validation confirms operational stability.

The milestone is officially **COMPLETE** and approved for baseline merge.