import 'dart:async';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:path/path.dart' as p;
import '../artifact_manager.dart';
import '../build_result.dart';
import 'build_provider.dart';
import 'cloud_build_api_client.dart';

/// Callback invoked when remote build status, phase, or logs update.
/// Holds runtime configuration for Cloud Build connections across projects.
class CloudBuildConfig {
  static Uri defaultEndpoint = Uri.parse('http://172.16.37.102:8000');
}
typedef CloudBuildProgressCallback = void Function(String statusMessage, String? logSnippet);

/// Executes Android builds remotely via the Nomad Cloud Build API (AL-6/AL-7).
class CloudBuildProvider implements BuildProvider {
  void setEndpoint(Uri newEndpoint) { apiClient.setBaseUrl(newEndpoint); }
  final CloudBuildApiClient apiClient;
  final WorkspaceRepository? workspaceRepository;
  final FileContentRepository? contentRepository;
  final ArtifactManager? artifactManager;
  final CloudBuildProgressCallback? onProgress;
  final Duration pollInterval;

  bool _isCancelled = false;
  String? _activeBuildId;

  CloudBuildProvider({
    CloudBuildApiClient? apiClient,
    Uri? endpoint,
    this.workspaceRepository,
    this.contentRepository,
    this.artifactManager,
    this.onProgress,
    this.pollInterval = const Duration(seconds: 2),
  }) : apiClient = apiClient ?? CloudBuildApiClient(baseUrl: endpoint ?? CloudBuildConfig.defaultEndpoint);

  /// Currently active remote build ID, if any.
  String? get activeBuildId => _activeBuildId;

  @override
  Future<BuildCapabilities> getCapabilities() async {
    try {
      final health = await apiClient.checkHealth(timeout: const Duration(seconds: 3));
      if (health.isHealthy) {
        return BuildCapabilities(
          providerType: BuildProviderType.remoteRunner,
          providerName: 'Nomad Cloud Builder (${apiClient.baseUrl.host})',
          isAvailable: true,
          supportsCompose: true,
          supportsOffline: false,
          supportedJdkVersions: const ['17', '21'],
        );
      } else {
        return BuildCapabilities(
          providerType: BuildProviderType.remoteRunner,
          providerName: 'Nomad Cloud Builder (Degraded)',
          isAvailable: false,
          supportsCompose: true,
          supportsOffline: false,
          unavailableReason: 'Cloud build service reported unhealthy status: ${health.status}',
        );
      }
    } catch (e) {
      return BuildCapabilities(
        providerType: BuildProviderType.remoteRunner,
        providerName: 'Nomad Cloud Builder (Disconnected)',
        isAvailable: false,
        supportsCompose: true,
        supportsOffline: false,
        unavailableReason: 'Cloud build service unreachable at ${apiClient.baseUrl}: $e',
      );
    }
  }

  /// Extracts in-memory workspace files from SQLite for [projectId] with normalized relative paths.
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
        // Security sanitization: reject traversal or absolute segments
        if (relPath.startsWith('/') || relPath.contains('..')) continue;
        final text = await contentRepository!.readFile(projectId, node.id);
        fileMap[relPath] = text;
      }
    }
    return fileMap;
  }

  /// Derives an Android package name from the workspace AndroidManifest.xml or defaults.
  String _resolvePackageName(Map<String, String> files) {
    for (final entry in files.entries) {
      if (entry.key.endsWith('AndroidManifest.xml')) {
        final match = RegExp(r'package\s*=\s*"([^"]+)"').firstMatch(entry.value);
        if (match != null && match.group(1) != null) {
          final pkg = match.group(1)!.trim();
          if (RegExp(r'^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$').hasMatch(pkg)) {
            return pkg;
          }
        }
      }
    }
    return 'com.nomad.app';
  }

  /// Sanitizes the project identifier for the Cloud Build API.
  String _resolveProjectName(EntityId projectId) {
    final sanitized = projectId.value.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return sanitized.isNotEmpty ? sanitized : 'NomadApp';
  }

  @override
  Future<BuildResult> build(BuildRequest request) async {
    final sw = Stopwatch()..start();
    _isCancelled = false;
    _activeBuildId = null;

    try {
      // 1. Snapshot workspace files from SQLite
      onProgress?.call('Snapshotting project workspace...', null);
      final files = await _snapshotProjectFiles(request.projectId);

      if (_isCancelled) {
        sw.stop();
        return BuildResult(
          status: BuildStatus.cancelled,
          log: '',
          duration: sw.elapsed,
          errorMessage: 'Build cancelled by user before submission',
        );
      }

      // 2. Prepare submission request
      final projectName = _resolveProjectName(request.projectId);
      final packageName = _resolvePackageName(files);
      final timeoutSecs = request.timeout.inSeconds.clamp(10, 900);

      final submission = CloudBuildSubmissionRequest(
        projectName: projectName,
        packageName: packageName,
        files: files,
        timeoutSeconds: timeoutSecs,
        cleanWorkspace: true,
      );

      // 3. Submit to Cloud Build API
      onProgress?.call('Connecting to cloud builder...', null);
      final accepted = await apiClient.submitBuild(submission);
      _activeBuildId = accepted.buildId;
      onProgress?.call('Build accepted (${accepted.buildId}). Waiting for worker...', null);

      if (_isCancelled) {
        sw.stop();
        return BuildResult(
          status: BuildStatus.cancelled,
          log: 'Build ${accepted.buildId} was admitted by server before client cancellation.',
          duration: sw.elapsed,
          errorMessage: 'Build cancelled by user',
        );
      }

      // 4. Lifecycle Polling Loop
      final pollDeadline = DateTime.now().add(request.timeout);
      CloudBuildStatusResponse? latestStatus;
      var consecutiveNetworkErrors = 0;

      while (DateTime.now().isBefore(pollDeadline) && !_isCancelled) {
        await Future.delayed(pollInterval);
        if (_isCancelled) break;

        try {
          latestStatus = await apiClient.getBuildStatus(accepted.buildId);
          consecutiveNetworkErrors = 0;

          final statusStr = latestStatus.status.toUpperCase();
          final durationText = latestStatus.durationSeconds != null
              ? '${latestStatus.durationSeconds!.toStringAsFixed(1)}s'
              : '${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)}s';

          if (statusStr == 'ACCEPTED') {
            onProgress?.call('Build queued on cloud server...', null);
          } else if (statusStr == 'RUNNING') {
            final logSnippet = latestStatus.logTail?.isNotEmpty == true
                ? latestStatus.logTail!.last
                : null;
            onProgress?.call('Compiling Android application ($durationText)...', logSnippet);
          } else if (statusStr == 'SUCCEEDED') {
            break;
          } else if (statusStr == 'FAILED') {
            break;
          }
        } on CloudApiException catch (e) {
          if (e.code == 'NETWORK_UNREACHABLE' || e.code == 'TIMEOUT') {
            consecutiveNetworkErrors++;
            onProgress?.call('Reconnecting to cloud builder (attempt $consecutiveNetworkErrors)...', null);
            if (consecutiveNetworkErrors >= 10) {
              rethrow;
            }
          } else {
            rethrow;
          }
        }
      }

      // Handle cancellation after poll loop
      if (_isCancelled) {
        sw.stop();
        return BuildResult(
          status: BuildStatus.cancelled,
          log: latestStatus?.logTail?.join('\n') ?? '',
          duration: sw.elapsed,
          errorMessage: 'Build cancelled by user',
        );
      }

      // Handle deadline expiry
      if (latestStatus == null || !latestStatus.isTerminal) {
        sw.stop();
        return BuildResult(
          status: BuildStatus.timeout,
          log: latestStatus?.logTail?.join('\n') ?? '',
          duration: sw.elapsed,
          errorMessage: 'Build timed out waiting for cloud compilation (${request.timeout.inSeconds}s)',
        );
      }

      // 5. Handle Compilation Failure
      if (latestStatus.isFailed) {
        sw.stop();
        final serverErr = latestStatus.error ?? 'Cloud compilation failed';
        return BuildResult(
          status: BuildStatus.failure,
          log: latestStatus.logTail?.join('\n') ?? serverErr,
          duration: sw.elapsed,
          errorMessage: serverErr,
        );
      }

      // 6. Handle Compilation Success & Artifact Delivery
      if (latestStatus.isSuccess) {
        onProgress?.call('Build succeeded! Retrieving APK artifact...', null);

        final storedPath = await _downloadVerifyAndStoreArtifact(
          buildId: accepted.buildId,
          projectId: request.projectId,
          metadata: latestStatus.artifact,
        );

        sw.stop();
        return BuildResult(
          status: BuildStatus.success,
          apkPath: storedPath,
          log: latestStatus.logTail?.join('\n') ?? 'Build completed successfully via Cloud Builder.',
          duration: sw.elapsed,
        );
      }

      sw.stop();
      return BuildResult(
        status: BuildStatus.failure,
        log: '',
        duration: sw.elapsed,
        errorMessage: 'Unexpected terminal status: ${latestStatus.status}',
      );
    } on CloudApiException catch (e) {
      sw.stop();
      return BuildResult(
        status: BuildStatus.failure,
        log: e.details ?? e.message,
        duration: sw.elapsed,
        errorMessage: 'Cloud Build API error (${e.code}): ${e.message}',
      );
    } catch (e) {
      sw.stop();
      return BuildResult(
        status: _isCancelled ? BuildStatus.cancelled : BuildStatus.failure,
        log: e.toString(),
        duration: sw.elapsed,
        errorMessage: 'Cloud build execution error: $e',
      );
    }
  }

  /// Downloads APK, cryptographically verifies SHA-256 and byte length, and stores via ArtifactManager.
  Future<String> _downloadVerifyAndStoreArtifact({
    required String buildId,
    required EntityId projectId,
    CloudArtifactMetadata? metadata,
  }) async {
    final tempDir = Directory.systemTemp;
    final tempApk = File(p.join(
      tempDir.path,
      'cloud_build_${buildId}_${DateTime.now().microsecondsSinceEpoch}.apk',
    ));

    try {
      // 1. Stream download to temporary file
      final downloadResult = await apiClient.downloadArtifact(
        buildId: buildId,
        destinationFile: tempApk,
      );

      // 2. Resolve expected SHA-256 digest
      final expectedSha = (metadata?.sha256.isNotEmpty == true
              ? metadata!.sha256
              : downloadResult.checksumSha256)
          ?.trim()
          .toLowerCase();

      if (expectedSha == null || expectedSha.isEmpty || expectedSha == '_') {
        throw StateError('Server provided no cryptographic SHA-256 checksum for build $buildId');
      }

      // 3. Verify file existence and non-zero size
      if (!await tempApk.exists()) {
        throw StateError('Downloaded APK file does not exist on disk.');
      }
      final actualSize = await tempApk.length();
      if (actualSize == 0) {
        throw StateError('Downloaded APK file is empty (0 bytes).');
      }

      // 4. Verify size against metadata if provided
      if (metadata != null && metadata.sizeBytes > 0 && actualSize != metadata.sizeBytes) {
        throw StateError(
          'APK size mismatch! Expected: ${metadata.sizeBytes} bytes, Actual: $actualSize bytes',
        );
      }

      // 5. Compute and verify local SHA-256 digest
      onProgress?.call('Verifying artifact integrity (SHA-256)...', null);
      final actualBytes = await tempApk.readAsBytes();
      final actualSha = sha256.convert(actualBytes).toString().toLowerCase();

      if (actualSha != expectedSha) {
        throw StateError(
          'APK SHA-256 mismatch!\nExpected: $expectedSha\nActual:   $actualSha',
        );
      }

      // 6. Commit to ArtifactManager
      onProgress?.call('Saving APK to local artifact store...', null);
      if (artifactManager == null) {
        throw StateError('ArtifactManager is null; cannot persist verified APK');
      }

      final storedArtifact = await artifactManager!.storeArtifact(
        projectId: projectId,
        sourceApkPath: tempApk.path,
      );

      // 7. Double check final stored file
      if (!await File(storedArtifact.filePath).exists()) {
        throw StateError('Stored artifact missing from ${storedArtifact.filePath}');
      }

      return storedArtifact.filePath;
    } finally {
      // Cleanup temporary download file in all scenarios
      if (await tempApk.exists()) {
        try {
          await tempApk.delete();
        } catch (_) {}
      }
    }
  }

  @override
  void cancel() {
    _isCancelled = true;
  }
}
