# MS-AL13.1 Incident & Root Cause Analysis (RCA) Ledger

## Incident INC-AL13.1-01: BuildSettingsRepository Compilation Failure
- **Date / Milestone:** MS-AL13.1
- **Severity:** P1 (Test suite execution blocked)
- **Symptom:** Error: String starting with ' must end with '.
- **Root Cause:** A PowerShell here-string containing single quotes was interpolated without proper escaping.
- **Corrective Action:** Fixed string escaping in build_settings_repository.dart. Added file-integrity validation before running tests.
- **Preventative Action:** PowerShell code writers must use UTF-8 file writes with verbatim @' ... '@ strings.

## Incident INC-AL13.1-02: LocalBuildServerProvider Interface Mismatch
- **Date / Milestone:** MS-AL13.1
- **Severity:** P1 (Test suite compilation blocked)
- **Symptom:** Unresolved getters and methods (progress, buildLog, getProjectTree, cancelBuild, getToken).
- **Root Cause:** Inadvertently referenced speculative API fields instead of production BuildProvider, BuildResult, and CloudBuildStatusResponse.
- **Corrective Action:** Surgically aligned LocalBuildServerProvider strictly to BuildProvider interface, CloudBuildApiClient models, and LocalServerSecureStorage.readToken().
- **Preventative Action:** Concrete build providers must directly implement the verified BuildProvider base abstraction.

## Incident INC-AL13.1-03: Empty SQL WHERE Clause
- **Date / Milestone:** MS-AL13.1
- **Severity:** P1 (SQLite query failure in unit tests)
- **Symptom:** DatabaseException(ffi sqlite_error 1: while preparing statement, near "=": syntax error).
- **Root Cause:** PowerShell interpolated ${AppDatabase.columnEnvKey} inside a string literal, resulting in an empty column name.
- **Corrective Action:** Patched query string to use literal column identifier 'key = ?'.
- **Preventative Action:** Do not interpolate Dart class constants into SQL statements via PowerShell replace scripts; use verbatim single-quoted replacements.

## Incident INC-AL13.1-04: Undefined AppShell Progress Setter
- **Date / Milestone:** MS-AL13.1
- **Severity:** P1 (APK compilation blocked)
- **Symptom:** Error: The setter '_buildStatusMessage' isn't defined for the type '_AppShellState'.
- **Root Cause:** Prototype code assigned status to _buildStatusMessage which does not exist in _AppShellState.
- **Corrective Action:** Aligned localServerProvider.onProgress callback with _buildController?.updateProgress(status).
- **Preventative Action:** Re-use established callback routing from adjacent providers (cloudProvider) rather than ad-hoc state mutation.

## Incident INC-AL13.1-05: BuildEnvironmentState Pathing Misalignment
- **Date / Milestone:** MS-AL13.1
- **Severity:** P2 (Analyzer failure)
- **Symptom:** error - Target of URI doesn't exist: '../android_build/providers/build_provider.dart'.
- **Root Cause:** Script created build_environment_state.dart in lib/data/state/ rather than lib/android_build/providers/.
- **Corrective Action:** Moved class to lib/android_build/providers/build_environment_state.dart and verified clean analysis.
- **Preventative Action:** Keep build orchestration state alongside build providers in lib/android_build/providers/.

## Incident INC-AL13.1-06: AppShell State Initialization Scoping
- **Date / Milestone:** MS-AL13.1
- **Severity:** P1 (Analyzer failure)
- **Symptom:** implicit_this_reference_in_initializer, undefined_named_parameter.
- **Root Cause:** Attempted to instantiate BuildEnvironmentState in class field initialization before 	his context was valid, and passed parameter to EditorView.
- **Corrective Action:** Converted to late final _environmentState, instantiated in initState(), and removed parameter from EditorView.
- **Preventative Action:** Complex state holders requiring other repository dependencies must always be initialized in initState().

## Incident INC-AL13.1-07: Unused _environmentState in AppShell
- **Date / Milestone:** MS-AL13.1
- **Severity:** P3 (Analyzer warning)
- **Symptom:** warning - The value of the field '_environmentState' isn't used.
- **Root Cause:** _environmentState was initialized in initState() but omitted when instantiating AndroidBuildController.
- **Corrective Action:** Passed environmentState: _environmentState to AndroidBuildController constructor via array insertion.
- **Preventative Action:** Ensure state holders are wired through to their consumer controllers during instantiation.

## Incident INC-AL13.1-08: WorkspaceView Environment Switcher Unreferenced & Missing Type Import
- **Date / Milestone:** MS-AL13.1
- **Severity:** P1 (Analyzer failure)
- **Symptom:** Undefined name 'BuildProviderType' and The declaration '_openEnvironmentSwitcher' isn't referenced in lib/ui/workspace_view.dart.
- **Root Cause:** In Block 20c, workspace_view.dart received the _openEnvironmentSwitcher modal bottom sheet method referencing BuildProviderType, but omitted importing ../android_build/providers/build_provider.dart and failed to insert the ActionChip caller in AppBar.actions.
- **Corrective Action:** Added build_provider.dart import and inserted ActionChip(key: const Key('environment_quick_switch_chip'), ...) in AppBar.actions listenable on widget.environmentState. Cleaned up secondary analyzer linter hints to achieve 0 issues.
- **Preventative Action:** Verify all enum types referenced in modal builder functions are explicitly imported and caller widgets are connected in the UI tree simultaneously.

## Incident INC-AL13.1-09: Test Harness HttpOverrides Loopback Socket Interception
- **Date / Milestone:** MS-AL13.1
- **Severity:** P2 (Test failure on loopback HTTP requests)
- **Symptom:** Unit tests simulating local server diagnostics failed with unexpected HTTP 400 bad request status on mock HttpServer.bind.
- **Root Cause:** Flutter's testing environment installs a global HttpOverrides that intercepts all outbound HTTP connections unless explicitly configured.
- **Corrective Action:** Set HttpOverrides.global = null; in test fixture setUp() to allow loopback socket communication between diagnostics client and test mock HTTP server.
- **Preventative Action:** Any unit test verifying raw HTTP client connectivity against ephemeral in-memory servers must explicitly clear or customize HttpOverrides.global.

## Incident INC-AL13.1-10: Controller Active Environment Snapshotting & Test Signature Speculation
- **Date / Milestone:** MS-AL13.1
- **Severity:** P1 (Controller failed to dispatch active environment & test compilation failed)
- **Symptom:** In AndroidBuildController, startBuild omitted environmentState?.activeProvider fallback when 	argetProviderType was not passed directly by caller. Test compilation failed with Type 'ProviderCapabilities' not found, No named parameter with the name 'settingsRepository', and undefined methods initialize and getSelectedBuildEnvironment.
- **Root Cause:** Controller assumed caller would always provide 	argetProviderType rather than snapshotting from internal environmentState. Test was authored against speculative API names instead of verified production signatures.
- **Corrective Action:** Patched AndroidBuildController.startBuild line 97 to snapshot 	argetProviderType: targetProviderType ?? environmentState?.activeProvider. Aligned test fixture strictly to BuildCapabilities, 
epository:, loadFromPersistence(), and getSelectedEnvironment(). All 7 dynamic switching scenarios passed.
- **Preventative Action:** Inspect production class definitions before authoring unit test fixtures. Ensure controller defaults explicit targeting to its injected reactive state holder.

## Incident INC-AL13.1-11: Workspace AppBar Actions Horizontal Overflow on Narrow Master Pane
- **Date / Milestone:** MS-AL13.1
- **Severity:** P3 (UI layout overflow)
- **Symptom:** Yellow/black striped overflow banner on build_diagnostics_button in WorkspaceView top bar when running in tablet master-detail split layout.
- **Root Cause:** Standard Material IconButtons allocate 48x48px per button and ActionChip uses default touch target padding. Combined with the project title and back button, the total width exceeded the ~280px left pane width.
- **Corrective Action:** Styled ActionChip with VisualDensity.compact, MaterialTapTargetSize.shrinkWrap, and reduced padding. Configured IconButtons with VisualDensity.compact, 4px padding, and 32px box constraints. Total actions width reduced by ~48px.
- **Preventative Action:** Any actions placed in master pane toolbars or sidebar headers must use compact visual density and tight horizontal padding.

## Incident INC-AL13.1-12: Local Build Server Premature 90-Second Timeout
- **Date / Milestone:** MS-AL13.1
- **Severity:** P1 (Build execution failure)
- **Symptom:** Local Windows server terminated build after 90 seconds with error: Build execution timed out after 90 seconds (outer safety limit).
- **Root Cause:** In BuildSettingsRepository, getLocalServerTimeout() fallback value was set to 30 seconds instead of 300. The server executor calculated outer_timeout = timeout_seconds + 60 = 90 seconds, which was insufficient for full Gradle compilation.
- **Corrective Action:** Updated BuildSettingsRepository.getLocalServerTimeout() to default to 300 seconds (5 minutes). Clamped provider submission timeout to a safe range of 60 to 1800 seconds.
- **Preventative Action:** Timeout configuration defaults in repositories must match the default constants of their respective configuration models (LocalBuildServerConfig.defaultTimeoutSeconds = 300).

## Incident INC-AL13.1-13: Targeted Script Mis-Matched AlertDialog actions and Typed Array Failure
- **Date / Milestone:** MS-AL13.1
- **Severity:** P1 (WorkspaceView dialog actions lost during scripted UI edit)
- **Symptom:** Block 24 printed Could not match old actions block; Block 25b matched _showCreateDialog's actions: [ instead of AppBar's actions: [ and failed InsertRange with Object[] to IEnumerable[string] conversion error.
- **Root Cause:** Unanchored regex actions:\s*\[ matched the first occurrence in the file (AlertDialog in _showCreateDialog) instead of scoping after Widget build(BuildContext context). Additionally, PowerShell array @(...) resolved to Object[] instead of [string[]].
- **Corrective Action:** Restored _showCreateDialog actions verbatim from HEAD and updated AppBar.actions using line-scoped search inside build() and explicit [string[]] typing.
- **Preventative Action:** Always anchor Dart widget block replacements to unique parent methods (such as Widget build(BuildContext context)), verify script exit codes before logging defects closed, and cast arrays to [string[]] before calling List[string].InsertRange.
## Incident INC-AL13.1-14: Legacy Cloud Orchestrator Test Mismatch on Provider Name
- **Date / Milestone:** MS-AL13.1
- **Severity:** P3 (Legacy regression test assertion failure)
- **Symptom:** `cloud_orchestrator_integration_test.dart` failed with `Expected: contains 'Target build provider (Cloud Build API) is unavailable', Actual: 'Target build provider (Cloud Build API (Codespaces)) is unavailable'`.
- **Root Cause:** Milestone AL-13 / MS-AL13.1 updated the explicit target display name in `BuildOrchestrator` for `remoteRunner` to `'Cloud Build API (Codespaces)'` to clearly distinguish it from `'Local Windows Server'`. The legacy test assertion was not updated to reflect the disambiguated name.
- **Corrective Action:** Updated `cloud_orchestrator_integration_test.dart` line 158 to expect `'Target build provider (Cloud Build API (Codespaces)) is unavailable'`.
- **Preventative Action:** When refining provider display names across multi-provider orchestrators, perform a global search across integration test assertions for provider display strings.

## Incident INC-AL13.1-15: Environment Selector Test Widget Count Invalidation on Provider Expansion
- **Date / Milestone:** MS-AL13.1
- **Severity:** P3 (Widget test failure)
- **Symptom:** `build_environment_selector_test.dart` failed with `Expected: exactly 2 matching candidates, Actual: Found 3 widgets with text "Unavailable: offline"`.
- **Root Cause:** When `build_environment_selector_test.dart` was originally written, the application supported 3 build providers (`codespaces`, `companion`, `hostLocal`). With only 1 available, exactly 2 widgets rendered with `'Unavailable: offline'`. MS-AL13.1 introduced `localServer` as a 4th provider, resulting in 3 unavailable widgets.
- **Corrective Action:** Updated test expectation in `build_environment_selector_test.dart` line 59 from `findsNWidgets(2)` to `findsNWidgets(3)`.
- **Preventative Action:** When adding new enum values to `BuildProviderType`, update UI tests that assert fixed widget counts across provider enumeration lists.
