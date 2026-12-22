import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/artifact_manager.dart';
import 'package:nomad_mobile/android_build/build_result.dart';
import 'package:nomad_mobile/android_build/providers/build_provider.dart';
import 'package:nomad_mobile/android_build/providers/cloud_build_provider.dart';
import 'package:path/path.dart' as p;

class FakeWorkspaceRepo implements WorkspaceRepository {
  final List<FileNode> nodes;
  FakeWorkspaceRepo(this.nodes);

  @override
  Future<List<FileNode>> getNodesForProject(EntityId projectId) async => nodes;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeContentRepo implements FileContentRepository {
  final Map<String, String> files;
  FakeContentRepo(this.files);

  @override
  Future<String> readFile(EntityId projectId, EntityId fileId) async =>
      files[fileId.value] ?? '';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('CloudBuildProvider Unit Tests', () {
    late HttpServer server;
    late Uri serverUri;
    late Directory tempDir;
    late ArtifactManager artifactManager;
    late EntityId testProjectId;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      serverUri = Uri.parse('http://${server.address.host}:${server.port}');
      tempDir = await Directory.systemTemp.createTemp('nomad_cloud_test_');
      artifactManager = ArtifactManager(baseDirectory: Directory(p.join(tempDir.path, 'artifacts')));
      testProjectId = const EntityId('proj_test123');
    });

    tearDown(() async {
      await server.close(force: true);
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('getCapabilities reports available when /health is healthy', () async {
      server.listen((HttpRequest request) {
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'status': 'healthy',
            'version': '1.0.0-AL6',
            'active_builds': 0,
            'queued_builds': 0,
            'total_tracked_builds': 5,
          }))
          ..close();
      });

      final provider = CloudBuildProvider(endpoint: serverUri);
      final caps = await provider.getCapabilities();
      expect(caps.providerType, equals(BuildProviderType.remoteRunner));
      expect(caps.isAvailable, isTrue);
      expect(caps.supportsCompose, isTrue);
      expect(caps.supportsOffline, isFalse);
    });

    test('getCapabilities reports unavailable when server is unreachable', () async {
      await server.close(force: true);
      final provider = CloudBuildProvider(endpoint: serverUri);
      final caps = await provider.getCapabilities();
      expect(caps.isAvailable, isFalse);
      expect(caps.unavailableReason, contains('unreachable'));
    });

    test('full workflow: submit, poll, download, verify SHA-256 and store in ArtifactManager', () async {
      final fakeApk = utf8.encode('REAL_COMPILED_APK_BINARY_DATA');
      final fakeSha256 = sha256.convert(fakeApk).toString();
      final progressEvents = <String>[];
      const expectedToken = 'prov_test_token_xyz';

      server.listen((HttpRequest request) async {
        final path = request.uri.path;
        expect(request.headers.value(HttpHeaders.authorizationHeader), equals('Bearer $expectedToken'));

        if (path == '/api/v1/builds' && request.method == 'POST') {
          request.response
            ..statusCode = HttpStatus.accepted
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'build_id': 'bld_success',
              'status': 'ACCEPTED',
              'created_at': '2026-12-20T10:00:00Z',
              'poll_url': 'http://127.0.0.1/api/v1/builds/bld_success',
            }))
            ..close();
        } else if (path == '/api/v1/builds/bld_success' && request.method == 'GET') {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'build_id': 'bld_success',
              'status': 'SUCCEEDED',
              'project_name': 'proj_test123',
              'package_name': 'com.nomad.app',
              'created_at': '2026-12-20T10:00:00Z',
              'duration_seconds': 12.3,
              'artifact': {
                'filename': 'app-release.apk',
                'size_bytes': fakeApk.length,
                'sha256': fakeSha256,
                'status': 'AVAILABLE',
              },
              'log_tail': ['BUILD SUCCESSFUL in 12s'],
            }))
            ..close();
        } else if (path == '/api/v1/builds/bld_success/artifact' && request.method == 'GET') {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.set('Content-Type', 'application/vnd.android.package-archive')
            ..headers.set('X-Checksum-SHA256', fakeSha256)
            ..add(fakeApk)
            ..close();
        }
      });

      final fakeWorkspace = FakeWorkspaceRepo([
        FileNode(
          id: const EntityId('file_1'),
          projectId: testProjectId,
          name: 'AndroidManifest.xml',
          type: FileNodeType.file,
          parentId: null,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ]);

      final fakeContent = FakeContentRepo({
        'file_1': '<manifest package="com.nomad.app"/>',
      });

      final provider = CloudBuildProvider(
        endpoint: serverUri,
        authToken: expectedToken,
        workspaceRepository: fakeWorkspace,
        contentRepository: fakeContent,
        artifactManager: artifactManager,
        pollInterval: const Duration(milliseconds: 50),
        onProgress: (status, log) => progressEvents.add(status),
      );

      final result = await provider.build(BuildRequest(projectId: testProjectId));

      expect(result.status, equals(BuildStatus.success));
      expect(result.apkPath, isNotNull);
      expect(await File(result.apkPath!).exists(), isTrue);

      final storedArtifacts = await artifactManager.listArtifacts(testProjectId);
      expect(storedArtifacts.length, equals(1));
      expect(storedArtifacts.first.filePath, equals(result.apkPath));
      expect(progressEvents, contains('Snapshotting project workspace...'));
      expect(progressEvents, contains('Build accepted (bld_success). Waiting for worker...'));
    });

    test('handles 401 UNAUTHORIZED rejection with descriptive error message', () async {
      server.listen((HttpRequest request) {
        request.response
          ..statusCode = HttpStatus.unauthorized
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'error': {
              'code': 'UNAUTHORIZED',
              'message': 'Authentication failed: Invalid token.',
            }
          }))
          ..close();
      });

      final provider = CloudBuildProvider(
        endpoint: serverUri,
        artifactManager: artifactManager,
      );

      final result = await provider.build(BuildRequest(projectId: testProjectId));
      expect(result.status, equals(BuildStatus.failure));
      expect(result.errorMessage, contains('UNAUTHORIZED'));
      expect(result.errorMessage, contains('Authentication failed'));
    });

    test('rejects download when SHA-256 hash mismatches and cleans temp files', () async {
      final fakeApk = utf8.encode('REAL_APK_DATA');
      const badSha256 = '0000000000000000000000000000000000000000000000000000000000000000';

      server.listen((HttpRequest request) async {
        final path = request.uri.path;
        if (path == '/api/v1/builds') {
          request.response
            ..statusCode = HttpStatus.accepted
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'build_id': 'bld_tampered',
              'status': 'ACCEPTED',
              'created_at': '2026-12-20T10:00:00Z',
              'poll_url': '/poll',
            }))
            ..close();
        } else if (path == '/api/v1/builds/bld_tampered') {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'build_id': 'bld_tampered',
              'status': 'SUCCEEDED',
              'project_name': 'proj_test123',
              'package_name': 'com.nomad.app',
              'created_at': '2026-12-20T10:00:00Z',
              'artifact': {
                'filename': 'app-release.apk',
                'size_bytes': fakeApk.length,
                'sha256': badSha256,
                'status': 'AVAILABLE',
              },
            }))
            ..close();
        } else if (path == '/api/v1/builds/bld_tampered/artifact') {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.set('X-Checksum-SHA256', badSha256)
            ..add(fakeApk)
            ..close();
        }
      });

      final provider = CloudBuildProvider(
        endpoint: serverUri,
        artifactManager: artifactManager,
        pollInterval: const Duration(milliseconds: 50),
      );

      final result = await provider.build(BuildRequest(projectId: testProjectId));
      expect(result.status, equals(BuildStatus.failure));
      expect(result.errorMessage, contains('SHA-256 mismatch'));

      final storedArtifacts = await artifactManager.listArtifacts(testProjectId);
      expect(storedArtifacts, isEmpty);
    });

    test('maps server FAILED status to BuildStatus.failure with logs', () async {
      server.listen((HttpRequest request) async {
        final path = request.uri.path;
        if (path == '/api/v1/builds') {
          request.response
            ..statusCode = HttpStatus.accepted
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'build_id': 'bld_fail', 'status': 'ACCEPTED', 'created_at': '', 'poll_url': ''}))
            ..close();
        } else if (path == '/api/v1/builds/bld_fail') {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'build_id': 'bld_fail',
              'status': 'FAILED',
              'project_name': 'proj_test123',
              'package_name': 'com.nomad.app',
              'created_at': '',
              'error': 'Compilation error in MainActivity.kt',
              'error_category': 'COMPILATION_ERROR',
              'log_tail': ['e: Unresolved reference: NonExistentClass', 'FAILURE: Build failed with an exception.'],
            }))
            ..close();
        }
      });

      final provider = CloudBuildProvider(
        endpoint: serverUri,
        artifactManager: artifactManager,
        pollInterval: const Duration(milliseconds: 50),
      );

      final result = await provider.build(BuildRequest(projectId: testProjectId));
      expect(result.status, equals(BuildStatus.failure));
      expect(result.errorMessage, contains('Compilation error in MainActivity.kt'));
      expect(result.log, contains('Unresolved reference'));
    });

    test('handles client-side cancellation gracefully', () async {
      server.listen((HttpRequest request) async {
        if (request.uri.path == '/api/v1/builds') {
          request.response
            ..statusCode = HttpStatus.accepted
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'build_id': 'bld_cancel', 'status': 'ACCEPTED', 'created_at': '', 'poll_url': ''}))
            ..close();
        } else {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'build_id': 'bld_cancel', 'status': 'RUNNING', 'project_name': '', 'package_name': '', 'created_at': ''}))
            ..close();
        }
      });

      final provider = CloudBuildProvider(
        endpoint: serverUri,
        artifactManager: artifactManager,
        pollInterval: const Duration(milliseconds: 50),
      );

      Future.delayed(const Duration(milliseconds: 80), () => provider.cancel());

      final result = await provider.build(BuildRequest(
        projectId: testProjectId,
        timeout: const Duration(seconds: 5),
      ));

      expect(result.status, equals(BuildStatus.cancelled));
      expect(result.errorMessage, contains('cancelled by user'));
    });
  });
}
