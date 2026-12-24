import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'cloud_build_api_client.dart';

/// Status of an individual diagnostic check stage.
enum DiagnosticStageStatus {
  notChecked,
  checking,
  passed,
  failed,
}

/// Result of an individual diagnostic check stage.
class DiagnosticCheck {
  final String title;
  final DiagnosticStageStatus status;
  final String? message;
  final String? errorDetails;

  const DiagnosticCheck({
    required this.title,
    this.status = DiagnosticStageStatus.notChecked,
    this.message,
    this.errorDetails,
  });

  bool get isPassed => status == DiagnosticStageStatus.passed;
  bool get isFailed => status == DiagnosticStageStatus.failed;

  DiagnosticCheck copyWith({
    String? title,
    DiagnosticStageStatus? status,
    String? message,
    String? errorDetails,
  }) {
    return DiagnosticCheck(
      title: title ?? this.title,
      status: status ?? this.status,
      message: message ?? this.message,
      errorDetails: errorDetails ?? this.errorDetails,
    );
  }
}

/// Comprehensive report containing the results of all 5 diagnostic stages.
class LocalServerDiagnosticReport {
  final DiagnosticCheck configCheck;
  final DiagnosticCheck networkCheck;
  final DiagnosticCheck healthCheck;
  final DiagnosticCheck authCheck;
  final DiagnosticCheck capabilityCheck;
  final List<String> troubleshootingTips;

  const LocalServerDiagnosticReport({
    required this.configCheck,
    required this.networkCheck,
    required this.healthCheck,
    required this.authCheck,
    required this.capabilityCheck,
    this.troubleshootingTips = const [],
  });

  bool get isReady =>
      configCheck.isPassed &&
      networkCheck.isPassed &&
      healthCheck.isPassed &&
      authCheck.isPassed &&
      capabilityCheck.isPassed;

  factory LocalServerDiagnosticReport.initial() {
    return const LocalServerDiagnosticReport(
      configCheck: DiagnosticCheck(title: 'Configuration'),
      networkCheck: DiagnosticCheck(title: 'Network Reachability'),
      healthCheck: DiagnosticCheck(title: 'Server Health'),
      authCheck: DiagnosticCheck(title: 'Authentication'),
      capabilityCheck: DiagnosticCheck(title: 'Build Capability'),
      troubleshootingTips: [],
    );
  }
}

/// Diagnostic service for testing and troubleshooting connectivity
/// to a local Windows Build Server.
///
/// Executes 5 ordered stages:
/// 1. Configuration Validation (URL format, scheme, host, port, token presence)
/// 2. Network Reachability (TCP socket probe)
/// 3. Server Health (GET /health)
/// 4. Authentication Probe (GET /api/v1/builds/bld_probe_nonexistent)
/// 5. Build Capability Check (Capacity & state verification)
class LocalServerDiagnosticsService {
  final HttpClient Function()? _httpClientFactory;

  LocalServerDiagnosticsService({HttpClient Function()? httpClientFactory})
      : _httpClientFactory = httpClientFactory;

  HttpClient _createHttpClient() =>
      _httpClientFactory?.call() ??
      (HttpClient()
        ..connectionTimeout = const Duration(seconds: 4)
        ..idleTimeout = const Duration(seconds: 4));

  /// Executes the full 5-stage diagnostic suite against [rawUrl] and [rawToken].
  Future<LocalServerDiagnosticReport> runDiagnostics({
    required String rawUrl,
    required String? rawToken,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final tips = <String>[];
    final trimmedUrl = rawUrl.trim();
    final trimmedToken = rawToken?.trim();

    // ========================================================
    // Stage 1: Configuration Validation
    // ========================================================
    Uri? uri;
    DiagnosticCheck configCheck;
    try {
      if (trimmedUrl.isEmpty) {
        throw const FormatException('Server URL cannot be empty.');
      }

      uri = Uri.parse(trimmedUrl);
      if (!uri.hasScheme || (uri.scheme != 'http' && uri.scheme != 'https')) {
        throw const FormatException('URL scheme must be http:// or https://');
      }

      if (uri.host.isEmpty) {
        throw const FormatException('Host address is missing.');
      }

      if (uri.host == '0.0.0.0') {
        throw const FormatException(
          '0.0.0.0 is the server bind address, not a client address. '
          'Enter the Windows computer\'s LAN IP (e.g. 192.168.x.x or 172.16.x.x).',
        );
      }

      // Security validation
      CloudBuildConfig.validateEndpointSecurity(uri);

      if (trimmedToken == null || trimmedToken.isEmpty) {
        configCheck = const DiagnosticCheck(
          title: 'Configuration',
          status: DiagnosticStageStatus.failed,
          message: 'Authentication token is required.',
          errorDetails: 'Missing token in configuration.',
        );
        tips.add('Generate or copy the NOMAD_AUTH_TOKEN from cloud-build-api\\.env.local');
        return LocalServerDiagnosticReport(
          configCheck: configCheck,
          networkCheck: const DiagnosticCheck(title: 'Network Reachability'),
          healthCheck: const DiagnosticCheck(title: 'Server Health'),
          authCheck: const DiagnosticCheck(title: 'Authentication'),
          capabilityCheck: const DiagnosticCheck(title: 'Build Capability'),
          troubleshootingTips: tips,
        );
      }

      configCheck = DiagnosticCheck(
        title: 'Configuration',
        status: DiagnosticStageStatus.passed,
        message: 'Valid (${uri.scheme}://${uri.host}:${uri.port})',
      );
    } catch (e) {
      configCheck = DiagnosticCheck(
        title: 'Configuration',
        status: DiagnosticStageStatus.failed,
        message: 'Invalid configuration',
        errorDetails: e.toString(),
      );
      tips.add('Check the URL format. Example: http://192.168.1.105:8000');
      return LocalServerDiagnosticReport(
        configCheck: configCheck,
        networkCheck: const DiagnosticCheck(title: 'Network Reachability'),
        healthCheck: const DiagnosticCheck(title: 'Server Health'),
        authCheck: const DiagnosticCheck(title: 'Authentication'),
        capabilityCheck: const DiagnosticCheck(title: 'Build Capability'),
        troubleshootingTips: tips,
      );
    }

    // ========================================================
    // Stage 2: Network Reachability (TCP Socket Probe)
    // ========================================================
    DiagnosticCheck networkCheck;
    final port = uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);
    try {
      final socket = await Socket.connect(uri.host, port, timeout: timeout);
      await socket.close();
      networkCheck = DiagnosticCheck(
        title: 'Network Reachability',
        status: DiagnosticStageStatus.passed,
        message: 'Host reachable at ${uri.host}:$port',
      );
    } on SocketException catch (e) {
      networkCheck = DiagnosticCheck(
        title: 'Network Reachability',
        status: DiagnosticStageStatus.failed,
        message: 'Cannot reach host',
        errorDetails: e.message,
      );
      tips.add('Verify that the Windows build server is running (scripts\\windows\\start_local_build_server.ps1).');
      tips.add('Ensure Windows Firewall allows inbound TCP connections on port $port.');
      tips.add('Ensure tablet and Windows PC are connected to the same Wi-Fi network.');
      if (uri.host == 'localhost' || uri.host == '127.0.0.1') {
        tips.add('Android devices cannot use 127.0.0.1 to reach Windows. Use the Windows LAN IP.');
      }
      return LocalServerDiagnosticReport(
        configCheck: configCheck,
        networkCheck: networkCheck,
        healthCheck: const DiagnosticCheck(title: 'Server Health'),
        authCheck: const DiagnosticCheck(title: 'Authentication'),
        capabilityCheck: const DiagnosticCheck(title: 'Build Capability'),
        troubleshootingTips: tips,
      );
    } on TimeoutException {
      networkCheck = const DiagnosticCheck(
        title: 'Network Reachability',
        status: DiagnosticStageStatus.failed,
        message: 'Connection timed out',
        errorDetails: 'Host did not respond within timeout.',
      );
      tips.add('Check Windows Firewall rules or Wi-Fi AP isolation settings.');
      return LocalServerDiagnosticReport(
        configCheck: configCheck,
        networkCheck: networkCheck,
        healthCheck: const DiagnosticCheck(title: 'Server Health'),
        authCheck: const DiagnosticCheck(title: 'Authentication'),
        capabilityCheck: const DiagnosticCheck(title: 'Build Capability'),
        troubleshootingTips: tips,
      );
    } catch (e) {
      networkCheck = DiagnosticCheck(
        title: 'Network Reachability',
        status: DiagnosticStageStatus.failed,
        message: 'Reachability error',
        errorDetails: e.toString(),
      );
      return LocalServerDiagnosticReport(
        configCheck: configCheck,
        networkCheck: networkCheck,
        healthCheck: const DiagnosticCheck(title: 'Server Health'),
        authCheck: const DiagnosticCheck(title: 'Authentication'),
        capabilityCheck: const DiagnosticCheck(title: 'Build Capability'),
        troubleshootingTips: tips,
      );
    }

    // ========================================================
    // Stage 3: Server Health (/health probe)
    // ========================================================
    DiagnosticCheck healthCheck;
    CloudHealthResponse? healthResponse;
    final client = _createHttpClient();
    try {
      final req = await client.getUrl(uri.resolve('/health')).timeout(timeout);
      final res = await req.close().timeout(timeout);
      final body = await utf8.decodeStream(res).timeout(timeout);

      if (res.statusCode == HttpStatus.ok) {
        final json = jsonDecode(body) as Map<String, dynamic>;
        healthResponse = CloudHealthResponse.fromJson(json);
        if (healthResponse.isHealthy) {
          healthCheck = DiagnosticCheck(
            title: 'Server Health',
            status: DiagnosticStageStatus.passed,
            message: 'Healthy (v${healthResponse.version}, ${healthResponse.activeBuilds} active)',
          );
        } else {
          healthCheck = DiagnosticCheck(
            title: 'Server Health',
            status: DiagnosticStageStatus.failed,
            message: 'Degraded (${healthResponse.status})',
          );
          tips.add('Server reported degraded status: ${healthResponse.status}');
        }
      } else {
        healthCheck = DiagnosticCheck(
          title: 'Server Health',
          status: DiagnosticStageStatus.failed,
          message: 'HTTP ${res.statusCode}',
          errorDetails: body,
        );
        tips.add('Server returned unexpected HTTP status ${res.statusCode} on /health endpoint.');
      }
    } catch (e) {
      healthCheck = DiagnosticCheck(
        title: 'Server Health',
        status: DiagnosticStageStatus.failed,
        message: 'Health probe failed',
        errorDetails: e.toString(),
      );
      tips.add('Server port is open but /health endpoint did not respond correctly.');
      client.close(force: true);
      return LocalServerDiagnosticReport(
        configCheck: configCheck,
        networkCheck: networkCheck,
        healthCheck: healthCheck,
        authCheck: const DiagnosticCheck(title: 'Authentication'),
        capabilityCheck: const DiagnosticCheck(title: 'Build Capability'),
        troubleshootingTips: tips,
      );
    }

    // ========================================================
    // Stage 4: Authentication Probe (Side-effect free GET)
    // ========================================================
    DiagnosticCheck authCheck;
    try {
      const probeBuildId = 'bld_probe_nonexistent_0000';
      final authReq = await client
          .getUrl(uri.resolve('/api/v1/builds/$probeBuildId'))
          .timeout(timeout);
      authReq.headers.set(HttpHeaders.authorizationHeader, 'Bearer $trimmedToken');
      authReq.headers.set('X-API-Key', trimmedToken);

      final authRes = await authReq.close().timeout(timeout);
      await utf8.decodeStream(authRes).timeout(timeout);

      if (authRes.statusCode == HttpStatus.notFound) {
        // HTTP 404 on nonexistent build ID means auth passed!
        authCheck = const DiagnosticCheck(
          title: 'Authentication',
          status: DiagnosticStageStatus.passed,
          message: 'Token accepted by server',
        );
      } else if (authRes.statusCode == HttpStatus.unauthorized) {
        authCheck = const DiagnosticCheck(
          title: 'Authentication',
          status: DiagnosticStageStatus.failed,
          message: 'Token rejected (HTTP 401 Unauthorized)',
          errorDetails: 'Server rejected the configured authentication token.',
        );
        tips.add('Check NOMAD_AUTH_TOKEN in cloud-build-api\\.env.local and re-enter in Nomad.');
      } else if (authRes.statusCode == HttpStatus.forbidden) {
        authCheck = const DiagnosticCheck(
          title: 'Authentication',
          status: DiagnosticStageStatus.failed,
          message: 'Access forbidden (HTTP 403 Forbidden)',
        );
        tips.add('Server denied access. Check permission settings.');
      } else {
        authCheck = DiagnosticCheck(
          title: 'Authentication',
          status: DiagnosticStageStatus.passed,
          message: 'Authenticated (HTTP ${authRes.statusCode})',
        );
      }
    } catch (e) {
      authCheck = DiagnosticCheck(
        title: 'Authentication',
        status: DiagnosticStageStatus.failed,
        message: 'Authentication probe error',
        errorDetails: e.toString(),
      );
      tips.add('Failed to complete authentication probe: $e');
    } finally {
      client.close(force: true);
    }

    // ========================================================
    // Stage 5: Build Capability
    // ========================================================
    DiagnosticCheck capabilityCheck;
    if (healthCheck.isPassed && authCheck.isPassed) {
      capabilityCheck = const DiagnosticCheck(
        title: 'Build Capability',
        status: DiagnosticStageStatus.passed,
        message: 'Ready for builds',
      );
    } else {
      capabilityCheck = const DiagnosticCheck(
        title: 'Build Capability',
        status: DiagnosticStageStatus.failed,
        message: 'Unavailable until health and auth pass',
      );
    }

    return LocalServerDiagnosticReport(
      configCheck: configCheck,
      networkCheck: networkCheck,
      healthCheck: healthCheck,
      authCheck: authCheck,
      capabilityCheck: capabilityCheck,
      troubleshootingTips: tips,
    );
  }
}
