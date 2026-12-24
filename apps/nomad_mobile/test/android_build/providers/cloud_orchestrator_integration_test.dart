import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/android_build_controller.dart';
import 'package:nomad_mobile/android_build/artifact_manager.dart';
import 'package:nomad_mobile/android_build/build_result.dart';
import 'package:nomad_mobile/android_build/providers/build_orchestrator.dart';
import 'package:nomad_mobile/android_build/providers/build_provider.dart';
import 'package:nomad_mobile/android_build/providers/cloud_build_provider.dart';
import 'package:nomad_mobile/android_build/providers/companion_build_provider.dart';
import 'package:path/path.dart' as p;

class MockLocalHostProvider implements BuildProvider {
  final bool isAvailable;
  MockLocalHostProvider({this.isAvailable = false});

  @override
  Future<BuildCapabilities> getCapabilities() async => BuildCapabilities(
        providerType: BuildProviderType.hostLocal,
        providerName: 'Mock Local Host',
        isAvailable: isAvailable,
      );

  @override
  Future<BuildResult> build(BuildRequest request) async => const BuildResult(
        status: BuildStatus.success,
        apkPath: '/fake/local.apk',
        log: 'Local build mock',
        duration: Duration(seconds: 1),
      );

  @override
  void cancel() {}
}

void main() {
  group('Cloud + Orchestrator Integration Tests', () {
    late HttpServer cloudServer;
    late Uri cloudUri;
    late Directory tempDir;
    late ArtifactManager artifactManager;
    late EntityId testProjectId;

    setUp(() async {
      cloudServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      cloudUri = Uri.parse('http://${cloudServer.address.host}:${cloudServer.port}');
      tempDir = await Directory.systemTemp.createTemp('nomad_orch_test_');
      artifactManager = ArtifactManager(baseDirectory: Directory(p.join(tempDir.path, 'artifacts')));
      testProjectId = const EntityId('proj_orch_123');
    });

    tearDown(() async {
      await cloudServer.close(force: true);
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('orchestrator routes explicitly to CloudBuildProvider and completes build', () async {
      final fakeApk = utf8.encode('CLOUD_APK_BYTES');
      final fakeSha256 = sha256.convert(fakeApk).toString();

      cloudServer.listen((HttpRequest request) {
        final path = request.uri.path;
        if (path == '/health') {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'status': 'healthy', 'version': '1.0.0-AL6', 'active_builds': 0, 'queued_builds': 0, 'total_tracked_builds': 1}))
            ..close();
        } else if (path == '/api/v1/builds' && request.method == 'POST') {
          request.response
            ..statusCode = HttpStatus.accepted
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'build_id': 'bld_orch_1', 'status': 'ACCEPTED', 'created_at': '', 'poll_url': ''}))
            ..close();
        } else if (path == '/api/v1/builds/bld_orch_1') {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'build_id': 'bld_orch_1',
              'status': 'SUCCEEDED',
              'project_name': 'proj_orch_123',
              'package_name': 'com.nomad.app',
              'created_at': '',
              'artifact': {'filename': 'app-release.apk', 'size_bytes': fakeApk.length, 'sha256': fakeSha256, 'status': 'AVAILABLE'},
            }))
            ..close();
        } else if (path == '/api/v1/builds/bld_orch_1/artifact') {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.set('X-Checksum-SHA256', fakeSha256)
            ..add(fakeApk)
            ..close();
        }
      });

      final localProvider = MockLocalHostProvider(isAvailable: false);
      final cloudProvider = CloudBuildProvider(
        endpoint: cloudUri,
        artifactManager: artifactManager,
        pollInterval: const Duration(milliseconds: 30),
      );
      final companionProvider = CompanionBuildProvider(
        endpoint: Uri.parse('http://127.0.0.1:9999'), // unreachable companion
        artifactManager: artifactManager,
      );

      final orchestrator = BuildOrchestrator(
        providers: [localProvider, cloudProvider, companionProvider],
      );

      final controller = AndroidBuildController(
        provider: orchestrator,
        artifactManager: artifactManager,
      );

      final result = await controller.startBuild(
        testProjectId,
        targetProviderType: BuildProviderType.remoteRunner,
      );

      expect(result.status, equals(BuildStatus.success));
      expect(controller.phase, equals(BuildPhase.success));
      expect(controller.lastArtifact, isNotNull);
      expect(controller.lastArtifact!.filePath, equals(result.apkPath));
    });

    test('zero silent fallback: if targeted Cloud is DOWN, orchestrator fails honestly', () async {
      await cloudServer.close(force: true); // Cloud is down

      final localProvider = MockLocalHostProvider(isAvailable: true); // Local host is available!
      final cloudProvider = CloudBuildProvider(
        endpoint: cloudUri,
        artifactManager: artifactManager,
      );

      final orchestrator = BuildOrchestrator(
        providers: [localProvider, cloudProvider],
      );

      final controller = AndroidBuildController(
        provider: orchestrator,
        artifactManager: artifactManager,
      );

      final result = await controller.startBuild(
        testProjectId,
        targetProviderType: BuildProviderType.remoteRunner,
      );

      // Must fail honestly instead of silently executing on LocalHost!
      expect(result.status, equals(BuildStatus.failure));
      expect(controller.phase, equals(BuildPhase.failure));
      expect(result.errorMessage, contains('Target build provider (Cloud Build API (Codespaces)) is unavailable'));
    });
  });
}
