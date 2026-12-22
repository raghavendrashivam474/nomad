import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_mobile/android_build/providers/cloud_build_api_client.dart';
import 'package:path/path.dart' as p;

void main() {
  group('CloudBuildApiClient Unit Tests', () {
    late HttpServer server;
    late Uri serverUri;
    late CloudBuildApiClient client;
    late Directory tempDir;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      serverUri = Uri.parse('http://${server.address.host}:${server.port}');
      client = CloudBuildApiClient(baseUrl: serverUri);
      tempDir = await Directory.systemTemp.createTemp('nomad_api_test_');
    });

    tearDown(() async {
      client.close(force: true);
      await server.close(force: true);
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('checkHealth returns healthy status response', () async {
      server.listen((HttpRequest request) {
        expect(request.uri.path, equals('/health'));
        expect(request.method, equals('GET'));
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'status': 'healthy',
            'version': '1.0.0-AL6',
            'active_builds': 1,
            'queued_builds': 0,
            'total_tracked_builds': 42,
          }))
          ..close();
      });

      final health = await client.checkHealth();
      expect(health.isHealthy, isTrue);
      expect(health.version, equals('1.0.0-AL6'));
      expect(health.activeBuilds, equals(1));
      expect(health.totalTrackedBuilds, equals(42));
    });

    test('submitBuild sends valid payload and parses 202 ACCEPTED', () async {
      server.listen((HttpRequest request) async {
        expect(request.uri.path, equals('/api/v1/builds'));
        expect(request.method, equals('POST'));

        final body = await utf8.decodeStream(request);
        final json = jsonDecode(body) as Map<String, dynamic>;
        expect(json['project_name'], equals('MyTestApp'));
        expect(json['package_name'], equals('com.example.test'));
        expect(json['files'], containsPair('app/src/main/AndroidManifest.xml', '<manifest/>'));

        request.response
          ..statusCode = HttpStatus.accepted
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'build_id': 'bld_abc123',
            'status': 'ACCEPTED',
            'created_at': '2026-12-20T10:00:00Z',
            'poll_url': 'http://127.0.0.1:8000/api/v1/builds/bld_abc123',
          }))
          ..close();
      });

      final resp = await client.submitBuild(const CloudBuildSubmissionRequest(
        projectName: 'MyTestApp',
        packageName: 'com.example.test',
        files: {'app/src/main/AndroidManifest.xml': '<manifest/>'},
      ));

      expect(resp.buildId, equals('bld_abc123'));
      expect(resp.status, equals('ACCEPTED'));
      expect(resp.pollUrl, contains('bld_abc123'));
    });

    test('injects Authorization Bearer and X-API-Key headers when token is set', () async {
      const testToken = 'secret_test_token_12345';
      final authedClient = CloudBuildApiClient(
        baseUrl: serverUri,
        authToken: testToken,
      );

      server.listen((HttpRequest request) {
        expect(request.headers.value(HttpHeaders.authorizationHeader), equals('Bearer $testToken'));
        expect(request.headers.value('X-API-Key'), equals(testToken));
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'status': 'healthy', 'version': '1.0.0', 'active_builds': 0, 'queued_builds': 0, 'total_tracked_builds': 0}))
          ..close();
      });

      final health = await authedClient.checkHealth();
      expect(health.isHealthy, isTrue);
      authedClient.close(force: true);
    });

    test('submitBuild parses 401 UNAUTHORIZED error envelope', () async {
      server.listen((HttpRequest request) {
        request.response
          ..statusCode = HttpStatus.unauthorized
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'error': {
              'code': 'UNAUTHORIZED',
              'message': 'Invalid or missing authentication token.',
            }
          }))
          ..close();
      });

      expect(
        () => client.submitBuild(const CloudBuildSubmissionRequest(files: {})),
        throwsA(isA<CloudApiException>()
            .having((e) => e.statusCode, 'statusCode', equals(401))
            .having((e) => e.code, 'code', equals('UNAUTHORIZED'))
            .having((e) => e.isUnauthorized, 'isUnauthorized', isTrue)
            .having((e) => e.message, 'message', contains('Invalid or missing'))),
      );
    });

    test('submitBuild parses 503 CAPACITY_REACHED error envelope', () async {
      server.listen((HttpRequest request) {
        request.response
          ..statusCode = HttpStatus.serviceUnavailable
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'error': {
              'code': 'CAPACITY_REACHED',
              'message': 'Build admission rejected: Server in-flight capacity reached.',
            }
          }))
          ..close();
      });

      expect(
        () => client.submitBuild(const CloudBuildSubmissionRequest(files: {})),
        throwsA(isA<CloudApiException>()
            .having((e) => e.statusCode, 'statusCode', equals(503))
            .having((e) => e.code, 'code', equals('CAPACITY_REACHED'))
            .having((e) => e.message, 'message', contains('capacity reached'))),
      );
    });

    test('getBuildStatus parses SUCCEEDED status with artifact metadata', () async {
      server.listen((HttpRequest request) {
        expect(request.uri.path, equals('/api/v1/builds/bld_123'));
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'build_id': 'bld_123',
            'status': 'SUCCEEDED',
            'project_name': 'NomadApp',
            'package_name': 'com.nomad.app',
            'created_at': '2026-12-20T10:00:00Z',
            'duration_seconds': 14.5,
            'artifact': {
              'filename': 'app-release.apk',
              'size_bytes': 2048576,
              'sha256': 'a1b2c3d4e5f6',
              'status': 'AVAILABLE',
            },
            'artifact_download_url': 'http://127.0.0.1/api/v1/builds/bld_123/artifact',
            'artifact_expired': false,
            'log_tail': ['BUILD SUCCESSFUL in 14s'],
          }))
          ..close();
      });

      final status = await client.getBuildStatus('bld_123');
      expect(status.buildId, equals('bld_123'));
      expect(status.isSuccess, isTrue);
      expect(status.isTerminal, isTrue);
      expect(status.durationSeconds, equals(14.5));
      expect(status.artifact, isNotNull);
      expect(status.artifact!.sha256, equals('a1b2c3d4e5f6'));
      expect(status.logTail, contains('BUILD SUCCESSFUL in 14s'));
    });

    test('getBuildStatus parses 404 BUILD_NOT_FOUND', () async {
      server.listen((HttpRequest request) {
        request.response
          ..statusCode = HttpStatus.notFound
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'error': {
              'code': 'BUILD_NOT_FOUND',
              'message': "Build ID 'bld_nonexistent' was not found.",
            }
          }))
          ..close();
      });

      expect(
        () => client.getBuildStatus('bld_nonexistent'),
        throwsA(isA<CloudApiException>()
            .having((e) => e.statusCode, 'statusCode', equals(404))
            .having((e) => e.code, 'code', equals('BUILD_NOT_FOUND'))),
      );
    });

    test('downloadArtifact streams binary and captures X-Checksum-SHA256 header', () async {
      final fakeApkBytes = utf8.encode('PK_FAKE_ZIP_APK_BINARY_CONTENT');
      const expectedChecksum = 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';

      server.listen((HttpRequest request) {
        expect(request.uri.path, equals('/api/v1/builds/bld_999/artifact'));
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.set('Content-Type', 'application/vnd.android.package-archive')
          ..headers.set('X-Checksum-SHA256', expectedChecksum)
          ..add(fakeApkBytes)
          ..close();
      });

      final targetFile = File(p.join(tempDir.path, 'downloaded.apk'));
      final result = await client.downloadArtifact(
        buildId: 'bld_999',
        destinationFile: targetFile,
      );

      expect(await targetFile.exists(), isTrue);
      expect(await targetFile.readAsBytes(), equals(fakeApkBytes));
      expect(result.checksumSha256, equals(expectedChecksum));
      expect(result.byteLength, equals(fakeApkBytes.length));
    });

    test('downloadArtifact handles 410 ARTIFACT_EXPIRED', () async {
      server.listen((HttpRequest request) {
        request.response
          ..statusCode = HttpStatus.gone
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'error': {
              'code': 'ARTIFACT_EXPIRED',
              'message': 'Artifact retention period has expired.',
            }
          }))
          ..close();
      });

      final targetFile = File(p.join(tempDir.path, 'downloaded.apk'));
      expect(
        () => client.downloadArtifact(buildId: 'bld_old', destinationFile: targetFile),
        throwsA(isA<CloudApiException>()
            .having((e) => e.statusCode, 'statusCode', equals(410))
            .having((e) => e.code, 'code', equals('ARTIFACT_EXPIRED'))),
      );
      expect(await targetFile.exists(), isFalse);
    });

    test('rejects insecure remote HTTP endpoint by default', () async {
      final insecureRemoteClient = CloudBuildApiClient(
        baseUrl: Uri.parse('http://build.nomad.example.com:8000'),
      );

      expect(
        () => insecureRemoteClient.checkHealth(),
        throwsA(isA<CloudApiException>()
            .having((e) => e.code, 'code', equals('INSECURE_ENDPOINT'))
            .having((e) => e.message, 'message', contains('HTTPS'))),
      );
      insecureRemoteClient.close(force: true);
    });

    test('handles unreachable socket gracefully', () async {
      await server.close(force: true); // close server immediately
      expect(
        () => client.checkHealth(),
        throwsA(isA<CloudApiException>()
            .having((e) => e.code, 'code', equals('NETWORK_UNREACHABLE'))),
      );
    });
  });
}
