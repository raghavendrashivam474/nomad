import 'dart:async';
import 'dart:io';
import 'package:nomad_core/nomad_core.dart';
import 'package:path/path.dart' as p;
import '../../data/repositories/build_settings_repository.dart';
import '../../data/repositories/local_server_secure_storage.dart';
import '../artifact_manager.dart';
import '../build_result.dart';
import 'build_provider.dart';
import 'cloud_build_api_client.dart';

typedef LocalBuildProgressCallback = void Function(String statusMessage, String? logSnippet);

/// Build provider that executes Android builds remotely on a Local Windows Build Server
/// (running FastAPI on port 8000) over the local area network.
///
/// Fully isolated from Codespaces CloudBuildProvider with independent client and configuration.
class LocalBuildServerProvider implements BuildProvider {
  final BuildSettingsRepository settingsRepository;
  final LocalServerSecureStorage secureStorage;
  final WorkspaceRepository? workspaceRepository;
  final FileContentRepository? contentRepository;
  final ArtifactManager? artifactManager;
  final LocalBuildProgressCallback? onProgress;
  final Duration pollInterval;

  CloudBuildApiClient? _apiClient;
  bool _isCancelled = false;
  String? _activeBuildId;

  LocalBuildServerProvider({
    required this.settingsRepository,
    required this.secureStorage,
    CloudBuildApiClient? apiClient,
    this.workspaceRepository,
    this.contentRepository,
    this.artifactManager,
    this.onProgress,
    this.pollInterval = const Duration(seconds: 2),
  }) : _apiClient = apiClient;

  /// Refreshes the internal API client with an updated endpoint and optional token.
  void refreshClient(Uri endpoint, [String? authToken]) {
    _apiClient = CloudBuildApiClient(
      baseUrl: endpoint,
      authToken: authToken,
      allowInsecureHttpForRemote: true,
    );
  }

  /// Currently active build ID, if any.
  String? get activeBuildId => _activeBuildId;

  Future<CloudBuildApiClient?> _ensureClient() async {
    if (_apiClient != null) return _apiClient;

    final urlStr = await settingsRepository.getLocalServerUrl();
    if (urlStr == null || urlStr.trim().isEmpty) return null;

    final uri = Uri.tryParse(urlStr.trim());
    if (uri == null) return null;

    final token = await secureStorage.readToken();
    _apiClient = CloudBuildApiClient(
      baseUrl: uri,
      authToken: token,
      allowInsecureHttpForRemote: true,
    );
    return _apiClient;
  }

  @override
  Future<BuildCapabilities> getCapabilities() async {
    final client = await _ensureClient();
    if (client == null) {
      return const BuildCapabilities(
        providerType: BuildProviderType.localServer,
        providerName: 'Local Windows Server',
        isAvailable: false,
        unavailableReason: 'Local Windows build server is not configured or URL is missing.',
      );
    }

    try {
      final health = await client.checkHealth(timeout: const Duration(seconds: 3));
      if (health.isHealthy) {
        return BuildCapabilities(
          providerType: BuildProviderType.localServer,
          providerName: 'Local Windows Server (${client.baseUrl.host}:${client.baseUrl.port})',
          isAvailable: true,
          supportsCompose: true,
          supportsOffline: false,
          supportedJdkVersions: const ['17', '21'],
        );
      } else {
        return BuildCapabilities(
          providerType: BuildProviderType.localServer,
          providerName: 'Local Windows Server (${client.baseUrl.host}:${client.baseUrl.port})',
          isAvailable: false,
          unavailableReason: 'Server reported unhealthy status: ${health.status}',
        );
      }
    } catch (e) {
      return BuildCapabilities(
        providerType: BuildProviderType.localServer,
        providerName: 'Local Windows Server (${client.baseUrl.host}:${client.baseUrl.port})',
        isAvailable: false,
        unavailableReason: 'Cannot reach Local Windows Server at ${client.baseUrl}: $e',
      );
    }
  }

  @override
  void cancel() {
    _isCancelled = true;
  }

  @override
  Future<BuildResult> build(BuildRequest request) async {
    final sw = Stopwatch()..start();
    _isCancelled = false;
    _activeBuildId = null;

    final client = await _ensureClient();
    if (client == null) {
      sw.stop();
      return BuildResult(
        status: BuildStatus.failure,
        log: 'LocalBuildServerProvider: configuration is missing.',
        duration: sw.elapsed,
        errorMessage: 'Local Windows build server URL is missing or not configured.',
      );
    }

    try {
      onProgress?.call('Snapshotting project workspace...', null);
      final files = await _snapshotProjectFiles(request.projectId);

      if (_isCancelled) {
        sw.stop();
        return BuildResult(
          status: BuildStatus.cancelled,
          log: '',
          duration: sw.elapsed,
          errorMessage: 'Build cancelled by user before submission.',
        );
      }

      if (files.isEmpty) {
        sw.stop();
        return BuildResult(
          status: BuildStatus.failure,
          log: 'LocalBuildServerProvider: workspace contained 0 files.',
          duration: sw.elapsed,
          errorMessage: 'Project workspace is empty; no files to build.',
        );
      }

      final rawTimeout = await settingsRepository.getLocalServerTimeout();
      final timeoutSec = rawTimeout <= 0 ? 300 : rawTimeout.clamp(60, 1800);
      final submission = CloudBuildSubmissionRequest(
        projectName: 'NomadApp',
        packageName: 'com.nomad.app',
        files: files,
        timeoutSeconds: timeoutSec,
        cleanWorkspace: true,
      );

      onProgress?.call('Submitting build to Local Windows Server...', null);
      final accepted = await client.submitBuild(submission);
      _activeBuildId = accepted.buildId;
      onProgress?.call('Build accepted (${accepted.buildId}). Waiting for worker...', null);

      if (_isCancelled) {
        sw.stop();
        return BuildResult(
          status: BuildStatus.cancelled,
          log: 'Build ${accepted.buildId} was admitted by server before client cancellation.',
          duration: sw.elapsed,
          errorMessage: 'Build cancelled by user.',
        );
      }

      final pollDeadline = DateTime.now().add(request.timeout);
      CloudBuildStatusResponse? latestStatus;

      while (DateTime.now().isBefore(pollDeadline) && !_isCancelled) {
        await Future.delayed(pollInterval);
        if (_isCancelled) break;

        try {
          latestStatus = await client.getBuildStatus(accepted.buildId);
          final statusStr = latestStatus.status.toUpperCase();

          if (statusStr == 'ACCEPTED') {
            onProgress?.call('Build queued on Local Windows Server...', null);
          } else if (statusStr == 'RUNNING') {
            final logSnippet = latestStatus.logTail?.isNotEmpty == true ? latestStatus.logTail!.last : null;
            onProgress?.call('Compiling Android application on Windows host...', logSnippet);
          } else if (statusStr == 'SUCCEEDED' || statusStr == 'FAILED') {
            break;
          }
        } on CloudApiException catch (e) {
          if (e.code != 'NETWORK_UNREACHABLE' && e.code != 'TIMEOUT') {
            rethrow;
          }
        }
      }

      if (_isCancelled) {
        sw.stop();
        return BuildResult(
          status: BuildStatus.cancelled,
          log: latestStatus?.logTail?.join('\n') ?? '',
          duration: sw.elapsed,
          errorMessage: 'Build cancelled by user.',
        );
      }

      if (latestStatus == null) {
        sw.stop();
        return BuildResult(
          status: BuildStatus.timeout,
          log: '',
          duration: sw.elapsed,
          errorMessage: 'Build timed out waiting for server response.',
        );
      }

      if (latestStatus.status.toUpperCase() == 'SUCCEEDED') {
        onProgress?.call('Build succeeded! Retrieving APK artifact...', null);
        String? storedApkPath;

        if (latestStatus.artifact != null && artifactManager != null) {
          final tempDir = Directory.systemTemp;
          final tempApk = File(p.join(
            tempDir.path,
            'local_build_${accepted.buildId}_${DateTime.now().microsecondsSinceEpoch}.apk',
          ));
          await client.downloadArtifact(
            buildId: accepted.buildId,
            destinationFile: tempApk,
          );
          final stored = await artifactManager!.storeArtifact(
            projectId: request.projectId,
            sourceApkPath: tempApk.path,
          );
          storedApkPath = stored.filePath;
          if (await tempApk.exists()) {
            await tempApk.delete().catchError((_) => tempApk);
          }
        }

        sw.stop();
        return BuildResult(
          status: BuildStatus.success,
          apkPath: storedApkPath,
          log: latestStatus.logTail?.join('\n') ?? 'Build completed successfully on Local Windows Server.',
          duration: sw.elapsed,
        );
      } else {
        sw.stop();
        return BuildResult(
          status: BuildStatus.failure,
          log: latestStatus.logTail?.join('\n') ?? latestStatus.error ?? 'Unknown error',
          duration: sw.elapsed,
          errorMessage: latestStatus.error ?? 'Build failed on Local Windows Server.',
        );
      }
    } on CloudApiException catch (e) {
      sw.stop();
      return BuildResult(
        status: BuildStatus.failure,
        log: e.details ?? e.message,
        duration: sw.elapsed,
        errorMessage: 'Local Windows Server API error: ${e.message}',
      );
    } catch (e) {
      sw.stop();
      return BuildResult(
        status: BuildStatus.failure,
        log: e.toString(),
        duration: sw.elapsed,
        errorMessage: 'Local Windows Server error: $e',
      );
    }
  }

  Future<Map<String, String>> _snapshotProjectFiles(EntityId projectId) async {
    if (workspaceRepository == null || contentRepository == null) {
      return {};
    }
    final nodes = await workspaceRepository!.getNodesForProject(projectId);
    final nodeMap = <EntityId, FileNode>{for (final n in nodes) n.id: n};

    String resolvePath(FileNode node) {
      final segments = <String>[];
      FileNode? cur = node;
      while (cur != null) {
        segments.insert(0, cur.name);
        cur = cur.parentId != null ? nodeMap[cur.parentId] : null;
      }
      return p.joinAll(segments).replaceAll(r'\', '/');
    }

    final fileMap = <String, String>{};
    for (final node in nodes) {
      if (node.isFile) {
        final relPath = resolvePath(node);
        if (relPath.startsWith('/') || relPath.contains('..')) continue;
        final text = await contentRepository!.readFile(projectId, node.id);
        fileMap[relPath] = text;
      }
    }
    return fileMap;
  }
}