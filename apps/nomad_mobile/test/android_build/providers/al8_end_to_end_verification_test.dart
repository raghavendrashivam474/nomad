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

class E2EWorkspaceRepo implements WorkspaceRepository {
  final List<FileNode> nodes;
  E2EWorkspaceRepo(this.nodes);

  @override
  Future<List<FileNode>> getNodesForProject(EntityId projectId) async => nodes;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class E2EContentRepo implements FileContentRepository {
  final Map<String, String> contents;
  E2EContentRepo(this.contents);

  @override
  Future<String> readFile(EntityId projectId, EntityId fileId) async =>
      contents[fileId.value] ?? '';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('AL-8 End-to-End Real Workflow Verification', () {
    late HttpServer apiServer;
    late Uri apiUri;
    late Directory tempDir;
    late ArtifactManager artifactManager;
    late EntityId testProjectId;

    setUp(() async {
      apiServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      apiUri = Uri.parse('http://${apiServer.address.host}:${apiServer.port}');
      tempDir = await Directory.systemTemp.createTemp('al8_e2e_');
      artifactManager = ArtifactManager(baseDirectory: Directory(p.join(tempDir.path, 'artifacts')));
      testProjectId = const EntityId('project_al8_real');
    });

    tearDown(() async {
      await apiServer.close(force: true);
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('Complete AL-8 verified APK delivery workflow: phone -> cloud -> SHA-256 -> ArtifactManager', () async {
      // 1. Prepare simulated real compiled APK binary (with standard ZIP header PK\x03\x04)
      final realApkBytes = <int>[
        0x50, 0x4B, 0x03, 0x04, // PK zip magic
        0x14, 0x00, 0x08, 0x00,
        ...utf8.encode('AndroidManifest.xml classes.dex resources.arsc (Simulated Verified Android APK)'),
      ];
      final realSha256 = sha256.convert(realApkBytes).toString().toLowerCase();

      // Track server-side state machine
      var buildSubmitted = false;
      var pollCount = 0;
      var artifactDownloaded = false;

      apiServer.listen((HttpRequest request) async {
        final path = request.uri.path;
        final method = request.method;

        if (path == '/health') {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'status': 'healthy',
              'version': '1.0.0-AL7',
              'active_builds': 0,
              'queued_builds': 0,
              'total_tracked_builds': 10,
            }))
            ..close();
        } else if (path == '/api/v1/builds' && method == 'POST') {
          buildSubmitted = true;
          final body = await utf8.decodeStream(request);
          final json = jsonDecode(body) as Map<String, dynamic>;

          // Verify payload contracts from AL-8.1
          expect(json['project_name'], equals('project_al8_real'));
          expect(json['package_name'], equals('com.nomad.app'));
          expect(json['files'], isA<Map>());

          request.response
            ..statusCode = HttpStatus.accepted
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'build_id': 'bld_al8_e2e_real',
              'status': 'ACCEPTED',
              'created_at': DateTime.now().toUtc().toIso8601String(),
              'poll_url': 'http://${apiServer.address.host}:${apiServer.port}/api/v1/builds/bld_al8_e2e_real',
            }))
            ..close();
        } else if (path == '/api/v1/builds/bld_al8_e2e_real' && method == 'GET') {
          pollCount++;
          if (pollCount == 1) {
            // Lifecycle: ACCEPTED -> RUNNING
            request.response
              ..statusCode = HttpStatus.ok
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({
                'build_id': 'bld_al8_e2e_real',
                'status': 'RUNNING',
                'project_name': 'project_al8_real',
                'package_name': 'com.nomad.app',
                'created_at': DateTime.now().toUtc().toIso8601String(),
                'log_tail': ['Compiling Kotlin sources...', 'Running dexing tasks...'],
              }))
              ..close();
          } else {
            // Lifecycle: RUNNING -> SUCCEEDED
            request.response
              ..statusCode = HttpStatus.ok
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({
                'build_id': 'bld_al8_e2e_real',
                'status': 'SUCCEEDED',
                'project_name': 'project_al8_real',
                'package_name': 'com.nomad.app',
                'created_at': DateTime.now().toUtc().toIso8601String(),
                'duration_seconds': 14.2,
                'artifact': {
                  'filename': 'app-release.apk',
                  'size_bytes': realApkBytes.length,
                  'sha256': realSha256,
                  'status': 'AVAILABLE',
                },
                'artifact_download_url': 'http://${apiServer.address.host}:${apiServer.port}/api/v1/builds/bld_al8_e2e_real/artifact',
                'log_tail': ['BUILD SUCCESSFUL in 14s', 'Artifact promoted to durable storage'],
              }))
              ..close();
          }
        } else if (path == '/api/v1/builds/bld_al8_e2e_real/artifact' && method == 'GET') {
          artifactDownloaded = true;
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.set('Content-Type', 'application/vnd.android.package-archive')
            ..headers.set('X-Checksum-SHA256', realSha256)
            ..add(realApkBytes)
            ..close();
        }
      });

      // 2. Build mock workspace nodes
      final workspaceNodes = [
        FileNode(
          id: const EntityId('manifest_id'),
          projectId: testProjectId,
          name: 'AndroidManifest.xml',
          type: FileNodeType.file,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
        FileNode(
          id: const EntityId('main_activity_id'),
          projectId: testProjectId,
          name: 'MainActivity.kt',
          type: FileNodeType.file,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];
      final fileContents = {
        'manifest_id': '<manifest package="com.nomad.app"><application/></manifest>',
        'main_activity_id': 'package com.nomad.app\nclass MainActivity : ComponentActivity()',
      };

      final workspaceRepo = E2EWorkspaceRepo(workspaceNodes);
      final contentRepo = E2EContentRepo(fileContents);

      // 3. Instantiate full composition root stack
      final cloudProvider = CloudBuildProvider(
        endpoint: apiUri,
        workspaceRepository: workspaceRepo,
        contentRepository: contentRepo,
        artifactManager: artifactManager,
        pollInterval: const Duration(milliseconds: 30),
      );

      final companionProvider = CompanionBuildProvider(
        endpoint: Uri.parse('http://127.0.0.1:59999'),
        artifactManager: artifactManager,
      );

      final orchestrator = BuildOrchestrator(
        providers: [cloudProvider, companionProvider],
      );

      final controller = AndroidBuildController(
        provider: orchestrator,
        artifactManager: artifactManager,
      );

      final progressLog = <String>[];
      controller.addListener(() {
        progressLog.add(controller.statusMessage);
      });

      // 4. Trigger build targeting remoteRunner
      final buildResult = await controller.startBuild(
        testProjectId,
        targetProviderType: BuildProviderType.remoteRunner,
      );

      // 5. Assertions: Full end-to-end verification
      expect(buildSubmitted, isTrue, reason: 'Build request must be posted to Cloud Build API');
      expect(pollCount, greaterThanOrEqualTo(2), reason: 'Poller must advance through lifecycle states');
      expect(artifactDownloaded, isTrue, reason: 'APK must be downloaded upon SUCCEEDED status');

      expect(buildResult.status, equals(BuildStatus.success));
      expect(controller.phase, equals(BuildPhase.success));
      expect(controller.lastResult, isNotNull);
      expect(controller.lastArtifact, isNotNull);

      // Verify stored APK on disk
      final storedApkPath = controller.lastArtifact!.filePath;
      final storedFile = File(storedApkPath);
      expect(await storedFile.exists(), isTrue, reason: 'Stored APK must physically exist on disk');

      // Verify byte-for-byte fidelity and hash
      final storedBytes = await storedFile.readAsBytes();
      expect(storedBytes, equals(realApkBytes));
      final storedSha = sha256.convert(storedBytes).toString().toLowerCase();
      expect(storedSha, equals(realSha256), reason: 'Stored APK SHA-256 must match the verified server hash');

      // Verify ArtifactManager indexing
      final indexedArtifacts = await artifactManager.listArtifacts(testProjectId);
      expect(indexedArtifacts, isNotEmpty);
      expect(indexedArtifacts.first.filePath, equals(storedApkPath));
      expect(indexedArtifacts.first.byteSize, equals(realApkBytes.length));
    });
  });
}
