# ADR-008: Local Build Server Connectivity & Dynamic Environment Switching

## Status
**ACCEPTED** (Revised and verified against production implementations)

## Context
Nomad Mobile supports multiple build execution backends (Codespaces, Local Windows Server, On-Device Companion, Host Local). Users need to switch between these environments dynamically without restarting the application or losing active build context. Additionally, connectivity to the Windows Host build server from physical Android devices over LAN requires robust IP configuration, firewall handling, side-effect-free diagnostics, and strict isolation from the protected GitHub Codespaces pipeline.

## Architectural Decisions

### 1. Narrow Reactive State (`BuildEnvironmentState`)
A lightweight `ChangeNotifier` scoped to the application:
- Holds the currently selected `BuildProviderType` in memory.
- Publishes selection changes to listening UI widgets (such as `WorkspaceView` quick-switch pill and `BuildEnvironmentSelector`).
- Coordinates with `BuildSettingsRepository` for persistence in SQLite.
- Does **NOT** own provider instances, credentials, health check timers, or HTTP clients.

### 2. Synchronous Persistence Before State Update
To prevent async race conditions where a user switches environments and initiates a build immediately:

```text
User selects environment
→ Validate selection
→ Persist to SQLite (await)
→ Update in-memory state
→ Notify UI listeners
→ Build button uses validated selection

```

The selection is synchronously written to SQLite before in-memory state changes are dispatched to UI listeners, ensuring zero race conditions between persistence and build execution.

### 3. Runtime Provider Resolution at Build Initiation

`AndroidBuildController.startBuild()` snapshots the active provider at the exact moment a build is initiated:

```dart
final targetProvider = targetProviderType ?? environmentState?.activeProvider ?? BuildProviderType.codespaces;
final request = BuildRequest(
  projectId: projectId,
  targetProviderType: targetProvider,
  // ...
);
await _orchestrator.build(request);

```

* The build uses a snapshot of the selected environment at initiation.
* If the user switches environments while a build is in progress, the active build continues uninterrupted on its original provider. The switch affects subsequent builds only.

### 4. Provider Lifecycle: Lazy, Decoupled Resolution

* Providers are instantiated independently and do not maintain persistent, permanent open connections.
* `LocalBuildServerProvider` manages its own `CloudBuildApiClient` instance configured with the Local Windows Server URL and secure token.
* `CloudBuildProvider` remains fully isolated and protected with its own dedicated client and Codespaces configuration.

### 5. Informational Health Indicators & Zero Silent Fallback

* Health indicators in `BuildEnvironmentSelector` and `BuildDiagnosticsSheet` are purely informational (`healthy`, `unhealthy`, `unknown`, `checking`).
* If a manually selected build environment is offline or unreachable, the build fails explicitly with actionable diagnostics. The system **never** performs silent automatic fallbacks across build environments.

### 6. Security & Credential Isolation

* Local Windows Build Server authentication tokens are stored in the Android Keystore / iOS Keychain via `flutter_secure_storage` (`LocalServerSecureStorage`).
* Endpoint URLs and timeouts (defaulting to `300s`) are stored in the SQLite key-value table `build_environment_settings`.
* Diagnostic authentication probing performs a side-effect-free `GET /api/v1/builds/bld_probe_nonexistent_0000` (`404` = valid token, `401` = unauthorized) and never creates dummy builds.

## Consequences

* **Zero-Restart Switching:** Instantaneous UI and runtime switching across all 4 environments.
* **Deterministic Build Routing:** Every build execution is strictly bound to its initiated provider snapshot.
* **Pipeline Integrity:** The GitHub Codespaces remote build pipeline remains completely protected with zero regressions.
* **Operational Clarity:** Clear failure categorization and step-by-step diagnostic remediation for LAN connectivity.