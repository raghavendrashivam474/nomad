import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/build_result.dart';
import 'package:nomad_mobile/android_build/providers/build_orchestrator.dart';
import 'package:nomad_mobile/android_build/providers/build_provider.dart';
import 'package:nomad_mobile/android_build/providers/cloud_build_api_client.dart';
import 'package:nomad_mobile/android_build/providers/cloud_build_provider.dart';
import 'package:nomad_mobile/android_build/providers/local_build_server_provider.dart';
import 'package:nomad_mobile/data/repositories/build_settings_repository.dart';
import 'package:nomad_mobile/data/repositories/local_server_secure_storage.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  group('MS-AL13.1 Provider Isolation & Codespaces Protection Gate', () {
    late Database db;
    late BuildSettingsRepository settingsRepo;
    late LocalServerSecureStorage secureStorage;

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
      secureStorage = LocalServerSecureStorage();
    });

    tearDown(() async {
      await db.close();
    });

    test('Local Windows Server configuration NEVER overwrites CloudBuildConfig statics', () async {
      // Establish baseline Codespaces static config
      final baselineCodespacesEndpoint = Uri.parse('https://codespaces-runner-abc.github.dev');
      const baselineCodespacesToken = 'codespaces_secret_token_12345';
      CloudBuildConfig.defaultEndpoint = baselineCodespacesEndpoint;
      CloudBuildConfig.authToken = baselineCodespacesToken;

      // Configure Local Windows Server
      const localUrl = 'http://172.16.36.230:8000';
      const localToken = 'local_windows_token_99999';

      await settingsRepo.saveLocalServerUrl(localUrl);

      final localProvider = LocalBuildServerProvider(
        settingsRepository: settingsRepo,
        secureStorage: secureStorage,
      );
      localProvider.refreshClient(Uri.parse(localUrl), localToken);

      // Verify Local settings saved in SQLite
      final retrievedUrl = await settingsRepo.getLocalServerUrl();
      expect(retrievedUrl, equals(localUrl));

      // MANDATORY INVARIANT: Codespaces statics MUST remain completely untouched!
      expect(CloudBuildConfig.defaultEndpoint, equals(baselineCodespacesEndpoint));
      expect(CloudBuildConfig.authToken, equals(baselineCodespacesToken));
    });

    test('BuildOrchestrator strictly enforces explicit target without silent fallback', () async {
      // Mock unconfigured local provider (unavailable)
      final localProvider = LocalBuildServerProvider(
        settingsRepository: settingsRepo,
        secureStorage: secureStorage,
      );

      // Mock available remote runner (Codespaces)
      final remoteServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      remoteServer.listen((HttpRequest req) {
        if (req.uri.path == '/health') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'status': 'healthy', 'version': '1.0.0'}))
            ..close();
        }
      });

      try {
        final cloudProvider = CloudBuildProvider(
          apiClient: CloudBuildApiClient(baseUrl: Uri.parse('http://127.0.0.1:${remoteServer.port}')),
        );

        final orchestrator = BuildOrchestrator(
          providers: [localProvider, cloudProvider],
        );

        // When Local Windows Server is EXPLICITLY targeted and unavailable,
        // it must produce an explicit failure — NEVER silently fall back to Codespaces!
        final result = await orchestrator.build(
          const BuildRequest(
            projectId: EntityId('proj_1'),
            buildType: 'debug',
            timeout: Duration(seconds: 5),
            targetProviderType: BuildProviderType.localServer,
          ),
        );

        expect(result.status, BuildStatus.failure);
        expect(result.errorMessage, contains('Local Windows Server'));
        expect(result.errorMessage, contains('unavailable'));
      } finally {
        await remoteServer.close(force: true);
      }
    });

    test('Codespaces provider functionality remains fully intact with independent client', () async {
      final remoteServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      remoteServer.listen((HttpRequest req) {
        if (req.uri.path == '/health') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'status': 'healthy', 'version': '1.0.0'}))
            ..close();
        }
      });

      try {
        final cloudProvider = CloudBuildProvider(
          endpoint: Uri.parse('http://127.0.0.1:${remoteServer.port}'),
          authToken: 'codespaces_token',
        );

        final caps = await cloudProvider.getCapabilities();
        expect(caps.providerType, BuildProviderType.remoteRunner);
        expect(caps.isAvailable, isTrue);
      } finally {
        await remoteServer.close(force: true);
      }
    });
  });
}
