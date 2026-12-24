import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_mobile/android_build/providers/local_server_diagnostics_service.dart';

void main() {
  group('LocalServerDiagnosticsService', () {
    late LocalServerDiagnosticsService service;

    setUp(() {
      service = LocalServerDiagnosticsService();
    });

    test('Stage 1 fails when URL is empty', () async {
      final report = await service.runDiagnostics(
        rawUrl: '',
        rawToken: 'secret_123',
      );

      expect(report.configCheck.isFailed, isTrue);
      expect(report.networkCheck.status, DiagnosticStageStatus.notChecked);
      expect(report.isReady, isFalse);
      expect(report.troubleshootingTips, isNotEmpty);
    });

    test('Stage 1 fails when 0.0.0.0 is used as client address', () async {
      final report = await service.runDiagnostics(
        rawUrl: 'http://0.0.0.0:8000',
        rawToken: 'secret_123',
      );

      expect(report.configCheck.isFailed, isTrue);
      expect(report.configCheck.errorDetails, contains('0.0.0.0'));
      expect(report.isReady, isFalse);
    });

    test('Stage 1 fails when token is missing or empty', () async {
      final report = await service.runDiagnostics(
        rawUrl: 'http://127.0.0.1:8000',
        rawToken: '   ',
      );

      expect(report.configCheck.isFailed, isTrue);
      expect(report.configCheck.message, contains('token is required'));
      expect(report.isReady, isFalse);
    });

    test('Stage 1 fails on insecure remote HTTP URL', () async {
      final report = await service.runDiagnostics(
        rawUrl: 'http://example.com:8000',
        rawToken: 'secret_123',
      );

      expect(report.configCheck.isFailed, isTrue);
      expect(report.isReady, isFalse);
    });

    test('Stage 2 fails with actionable tips when server host is unreachable', () async {
      // Port 59123 is closed locally
      final report = await service.runDiagnostics(
        rawUrl: 'http://127.0.0.1:59123',
        rawToken: 'secret_123',
        timeout: const Duration(milliseconds: 500),
      );

      expect(report.configCheck.isPassed, isTrue);
      expect(report.networkCheck.isFailed, isTrue);
      expect(report.healthCheck.status, DiagnosticStageStatus.notChecked);
      expect(report.troubleshootingTips, isNotEmpty);
      expect(report.troubleshootingTips.any((t) => t.contains('Firewall') || t.contains('running')), isTrue);
    });

    test('Stages 1-5 all pass against a healthy, authenticated server', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      const testToken = 'nomad_test_secret_token_12345';

      server.listen((HttpRequest request) {
        if (request.uri.path == '/health') {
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
        } else if (request.uri.path.startsWith('/api/v1/builds/bld_probe_')) {
          final auth = request.headers.value(HttpHeaders.authorizationHeader);
          if (auth == 'Bearer $testToken') {
            // Valid token -> 404 (nonexistent build, side-effect free proof)
            request.response
              ..statusCode = HttpStatus.notFound
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'code': 'BUILD_NOT_FOUND', 'message': 'Build not found'}))
              ..close();
          } else {
            // Invalid token -> 401
            request.response
              ..statusCode = HttpStatus.unauthorized
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'code': 'UNAUTHORIZED', 'message': 'Invalid token'}))
              ..close();
          }
        } else {
          request.response
            ..statusCode = HttpStatus.notFound
            ..close();
        }
      });

      try {
        final report = await service.runDiagnostics(
          rawUrl: 'http://127.0.0.1:${server.port}',
          rawToken: testToken,
        );

        expect(report.configCheck.isPassed, isTrue);
        expect(report.networkCheck.isPassed, isTrue);
        expect(report.healthCheck.isPassed, isTrue);
        expect(report.authCheck.isPassed, isTrue);
        expect(report.capabilityCheck.isPassed, isTrue);
        expect(report.isReady, isTrue);
      } finally {
        await server.close(force: true);
      }
    });

    test('Stage 4 reports failure when authentication token is rejected (HTTP 401)', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);

      server.listen((HttpRequest request) {
        if (request.uri.path == '/health') {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'status': 'healthy', 'version': '1.0.0'}))
            ..close();
        } else if (request.uri.path.startsWith('/api/v1/builds/')) {
          request.response
            ..statusCode = HttpStatus.unauthorized
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'code': 'UNAUTHORIZED', 'message': 'Token rejected'}))
            ..close();
        }
      });

      try {
        final report = await service.runDiagnostics(
          rawUrl: 'http://127.0.0.1:${server.port}',
          rawToken: 'wrong_bad_token',
        );

        expect(report.configCheck.isPassed, isTrue);
        expect(report.networkCheck.isPassed, isTrue);
        expect(report.healthCheck.isPassed, isTrue);
        expect(report.authCheck.isFailed, isTrue);
        expect(report.authCheck.message, contains('401'));
        expect(report.capabilityCheck.isFailed, isTrue);
        expect(report.isReady, isFalse);
      } finally {
        await server.close(force: true);
      }
    });
  });
}
