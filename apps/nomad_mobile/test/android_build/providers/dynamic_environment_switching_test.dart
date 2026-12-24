import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/android_build_controller.dart';
import 'package:nomad_mobile/android_build/build_result.dart';
import 'package:nomad_mobile/android_build/providers/build_environment_state.dart';
import 'package:nomad_mobile/android_build/providers/build_orchestrator.dart';
import 'package:nomad_mobile/android_build/providers/build_provider.dart';
import 'package:nomad_mobile/data/repositories/build_settings_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Test provider that records execution counts and supports simulated pauses.
class MockTargetedProvider implements BuildProvider {
  final BuildProviderType providerType;
  final bool isAvailable;
  final Duration simulatedBuildTime;

  int executionCount = 0;
  final List<BuildRequest> receivedRequests = [];
  Completer<void>? buildCompleter;

  MockTargetedProvider({
    required this.providerType,
    this.isAvailable = true,
    this.simulatedBuildTime = Duration.zero,
  });

  @override
  Future<BuildCapabilities> getCapabilities() async {
    return BuildCapabilities(
      providerType: providerType,
      providerName: providerType.name,
      isAvailable: isAvailable,
      unavailableReason: isAvailable ? null : 'Provider ${providerType.name} is offline or unreachable',
    );
  }

  @override
  Future<BuildResult> build(BuildRequest request) async {
    executionCount++;
    receivedRequests.add(request);

    if (simulatedBuildTime > Duration.zero) {
      await Future<void>.delayed(simulatedBuildTime);
    }
    if (buildCompleter != null) {
      await buildCompleter!.future;
    }

    if (!isAvailable) {
      return BuildResult(
        status: BuildStatus.failure,
        log: 'Provider $providerType is offline',
        duration: Duration.zero,
        errorMessage: 'Provider $providerType is unreachable',
      );
    }

    return BuildResult(
      status: BuildStatus.success,
      log: 'Build completed successfully on $providerType',
      duration: const Duration(milliseconds: 10),
      apkPath: '/artifacts/${request.projectId.value}-debug.apk',
    );
  }

  @override
  void cancel() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  group('MS-AL13.1 Dynamic Build Environment Switching Suite (7 Scenarios)', () {
    late Database db;
    late BuildSettingsRepository settingsRepo;
    late BuildEnvironmentState envState;
    late MockTargetedProvider cloudProvider;
    late MockTargetedProvider localServerProvider;
    late BuildOrchestrator orchestrator;
    late AndroidBuildController controller;

    setUp(() async {
      HttpOverrides.global = null;
      final dbFactory = databaseFactoryFfi;
      db = await dbFactory.openDatabase(inMemoryDatabasePath);
      await db.execute('''
        CREATE TABLE IF NOT EXISTS build_environment_settings (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        )
      ''');

      settingsRepo = BuildSettingsRepository(dbProvider: () async => db);
      envState = BuildEnvironmentState(repository: settingsRepo);
      await envState.loadFromPersistence();

      cloudProvider = MockTargetedProvider(providerType: BuildProviderType.remoteRunner);
      localServerProvider = MockTargetedProvider(providerType: BuildProviderType.localServer);

      orchestrator = BuildOrchestrator(providers: [cloudProvider, localServerProvider]);
      controller = AndroidBuildController(
        provider: orchestrator,
        environmentState: envState,
      );
    });

    tearDown(() async {
      await db.close();
    });

    // -------------------------------------------------------------------------
    // Scenario 1: Switch Cloud -> Local Windows -> build executes on Local
    // -------------------------------------------------------------------------
    test('Scenario 1: Switch Cloud -> Local Windows executes on Local Windows', () async {
      // Set to Cloud first
      await envState.setActiveProvider(BuildProviderType.remoteRunner);
      expect(envState.activeProvider, BuildProviderType.remoteRunner);

      // Switch to Local Windows
      await envState.setActiveProvider(BuildProviderType.localServer);
      expect(envState.activeProvider, BuildProviderType.localServer);

      final result = await controller.startBuild(const EntityId('proj_scen_1'));

      expect(result.status, BuildStatus.success);
      expect(localServerProvider.executionCount, 1);
      expect(cloudProvider.executionCount, 0);
      expect(localServerProvider.receivedRequests.last.targetProviderType, BuildProviderType.localServer);
    });

    // -------------------------------------------------------------------------
    // Scenario 2: Switch Local Windows -> Cloud -> build executes on Cloud
    // -------------------------------------------------------------------------
    test('Scenario 2: Switch Local Windows -> Cloud executes on Cloud Runner', () async {
      // Set to Local Windows first
      await envState.setActiveProvider(BuildProviderType.localServer);
      expect(envState.activeProvider, BuildProviderType.localServer);

      // Switch to Cloud
      await envState.setActiveProvider(BuildProviderType.remoteRunner);
      expect(envState.activeProvider, BuildProviderType.remoteRunner);

      final result = await controller.startBuild(const EntityId('proj_scen_2'));

      expect(result.status, BuildStatus.success);
      expect(cloudProvider.executionCount, 1);
      expect(localServerProvider.executionCount, 0);
      expect(cloudProvider.receivedRequests.last.targetProviderType, BuildProviderType.remoteRunner);
    });

    // -------------------------------------------------------------------------
    // Scenario 3: Switch environment mid-build -> active build finishes on original
    // -------------------------------------------------------------------------
    test('Scenario 3: Mid-build switch does not disrupt running build on original provider', () async {
      await envState.setActiveProvider(BuildProviderType.localServer);

      // Pause the build inside local provider
      final midBuildPause = Completer<void>();
      localServerProvider.buildCompleter = midBuildPause;

      // Start build asynchronously
      final buildFuture = controller.startBuild(const EntityId('proj_scen_3'));

      // Allow build to transition into building phase
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(controller.isBusy, isTrue);

      // Switch environment while build is running
      await envState.setActiveProvider(BuildProviderType.remoteRunner);
      expect(envState.activeProvider, BuildProviderType.remoteRunner);

      // Complete the paused build
      midBuildPause.complete();
      final result = await buildFuture;

      expect(result.status, BuildStatus.success);
      expect(localServerProvider.executionCount, 1, reason: 'Original build must finish on Local Windows');
      expect(cloudProvider.executionCount, 0, reason: 'Cloud provider must not have been invoked mid-build');
    });

    // -------------------------------------------------------------------------
    // Scenario 4: Subsequent build after mid-build switch executes on new provider
    // -------------------------------------------------------------------------
    test('Scenario 4: Subsequent build after mid-build switch targets newly selected provider', () async {
      await envState.setActiveProvider(BuildProviderType.localServer);

      final pause = Completer<void>();
      localServerProvider.buildCompleter = pause;

      final build1Future = controller.startBuild(const EntityId('proj_scen_4_first'));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Switch to Cloud mid-build
      await envState.setActiveProvider(BuildProviderType.remoteRunner);
      pause.complete();
      await build1Future;

      expect(localServerProvider.executionCount, 1);
      expect(cloudProvider.executionCount, 0);

      // Start SECOND build - must target newly selected provider (Cloud)
      final result2 = await controller.startBuild(const EntityId('proj_scen_4_second'));

      expect(result2.status, BuildStatus.success);
      expect(cloudProvider.executionCount, 1, reason: 'Second build must execute on Cloud');
      expect(localServerProvider.executionCount, 1, reason: 'Local server count must remain 1');
    });

    // -------------------------------------------------------------------------
    // Scenario 5: Local selected & offline -> explicit failure, zero silent fallback
    // -------------------------------------------------------------------------
    test('Scenario 5: Local Windows offline -> explicit failure, ZERO silent fallback to Cloud', () async {
      final offlineLocal = MockTargetedProvider(
        providerType: BuildProviderType.localServer,
        isAvailable: false,
      );
      final healthyCloud = MockTargetedProvider(
        providerType: BuildProviderType.remoteRunner,
        isAvailable: true,
      );

      final orch = BuildOrchestrator(providers: [healthyCloud, offlineLocal]);
      final ctrl = AndroidBuildController(provider: orch, environmentState: envState);

      await envState.setActiveProvider(BuildProviderType.localServer);

      final result = await ctrl.startBuild(const EntityId('proj_scen_5'));

      expect(result.status, BuildStatus.failure);
      expect(healthyCloud.executionCount, 0, reason: 'Must NEVER silently fall back to Cloud when Local is selected!');
      expect(result.errorMessage, contains('unavailable'));
    });

    // -------------------------------------------------------------------------
    // Scenario 6: Cloud selected & offline -> explicit failure, zero silent fallback
    // -------------------------------------------------------------------------
    test('Scenario 6: Cloud offline -> explicit failure, ZERO silent fallback to Local Windows', () async {
      final offlineCloud = MockTargetedProvider(
        providerType: BuildProviderType.remoteRunner,
        isAvailable: false,
      );
      final healthyLocal = MockTargetedProvider(
        providerType: BuildProviderType.localServer,
        isAvailable: true,
      );

      final orch = BuildOrchestrator(providers: [offlineCloud, healthyLocal]);
      final ctrl = AndroidBuildController(provider: orch, environmentState: envState);

      await envState.setActiveProvider(BuildProviderType.remoteRunner);

      final result = await ctrl.startBuild(const EntityId('proj_scen_6'));

      expect(result.status, BuildStatus.failure);
      expect(healthyLocal.executionCount, 0, reason: 'Must NEVER silently fall back to Local when Cloud is selected!');
      expect(result.errorMessage, contains('unavailable'));
    });

    // -------------------------------------------------------------------------
    // Scenario 7: Rapid environment toggling -> final state accurately reflected
    // -------------------------------------------------------------------------
    test('Scenario 7: Rapid environment toggling persists reliably without race conditions', () async {
      // Toggle rapidly back and forth
      await envState.setActiveProvider(BuildProviderType.localServer);
      await envState.setActiveProvider(BuildProviderType.remoteRunner);
      await envState.setActiveProvider(BuildProviderType.localServer);
      await envState.setActiveProvider(BuildProviderType.remoteRunner);
      await envState.setActiveProvider(BuildProviderType.localServer);

      expect(envState.activeProvider, BuildProviderType.localServer);

      // Verify SQLite persisted value directly matches in-memory state
      final persisted = await settingsRepo.getSelectedEnvironment();
      expect(persisted, BuildProviderType.localServer);

      // Now verify a build initiated immediately targets localServer
      final result = await controller.startBuild(const EntityId('proj_scen_7'));
      expect(result.status, BuildStatus.success);
      expect(localServerProvider.executionCount, 1);
      expect(cloudProvider.executionCount, 0);
    });
  });
}
