import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/build_result.dart';
import 'package:nomad_mobile/android_build/providers/build_provider.dart';
import 'package:nomad_mobile/android_build/providers/cloud_build_api_client.dart';
import 'package:nomad_mobile/android_build/providers/local_build_server_provider.dart';
import 'package:nomad_mobile/data/repositories/build_settings_repository.dart';
import 'package:nomad_mobile/data/repositories/local_server_secure_storage.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  group('LocalBuildServerProvider Unit Tests', () {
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

    test('getCapabilities reports unavailable when unconfigured', () async {
      final provider = LocalBuildServerProvider(
        settingsRepository: settingsRepo,
        secureStorage: secureStorage,
      );

      final caps = await provider.getCapabilities();
      expect(caps.providerType, BuildProviderType.localServer);
      expect(caps.isAvailable, isFalse);
      expect(caps.unavailableReason, contains('not configured'));
    });

    test('getCapabilities reports available when server responds healthy', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((HttpRequest request) {
        if (request.uri.path == '/health') {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'status': 'healthy', 'version': '1.0.0'}))
            ..close();
        }
      });

      try {
        await settingsRepo.saveLocalServerUrl('http://127.0.0.1:${server.port}');
        final apiClient = CloudBuildApiClient(baseUrl: Uri.parse('http://127.0.0.1:${server.port}'));

        final provider = LocalBuildServerProvider(
          settingsRepository: settingsRepo,
          secureStorage: secureStorage,
          apiClient: apiClient,
        );

        final caps = await provider.getCapabilities();
        expect(caps.providerType, BuildProviderType.localServer);
        expect(caps.isAvailable, isTrue);
        expect(caps.unavailableReason, isNull);
      } finally {
        await server.close(force: true);
      }
    });

    test('build fails immediately when provider is unconfigured', () async {
      final provider = LocalBuildServerProvider(
        settingsRepository: settingsRepo,
        secureStorage: secureStorage,
      );

      final result = await provider.build(
        const BuildRequest(
          projectId: EntityId('test_proj'),
          buildType: 'debug',
          timeout: Duration(seconds: 5),
          targetProviderType: BuildProviderType.localServer,
        ),
      );

      expect(result.status, BuildStatus.failure);
      expect(result.errorMessage, contains('missing'));
    });
  });
}
