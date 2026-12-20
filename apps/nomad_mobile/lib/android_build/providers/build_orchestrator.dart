import 'dart:async';
import 'dart:io';
import 'package:nomad_core/nomad_core.dart';
import '../build_result.dart';
import 'build_provider.dart';

/// Fallback provider invoked when no registered provider is currently available
/// or an explicitly targeted provider was unreachable.
class UnavailableFallbackProvider implements BuildProvider {
  final List<BuildCapabilities> probedCapabilities;
  final BuildProviderType? explicitTarget;
  final String? targetUnavailableReason;

  const UnavailableFallbackProvider({
    required this.probedCapabilities,
    this.explicitTarget,
    this.targetUnavailableReason,
  });

  @override
  Future<BuildCapabilities> getCapabilities() async {
    return BuildCapabilities(
      providerType: explicitTarget ?? BuildProviderType.onDeviceCompanion,
      providerName: 'No Available Provider',
      isAvailable: false,
      unavailableReason: targetUnavailableReason ?? 'No registered build provider is currently available.',
    );
  }

  @override
  Future<BuildResult> build(BuildRequest request) async {
    if (explicitTarget != null) {
      final targetName = explicitTarget == BuildProviderType.remoteRunner
          ? 'Cloud Build API'
          : explicitTarget == BuildProviderType.onDeviceCompanion
              ? 'On-Device Companion Agent'
              : 'Workstation Host';
      final reason = targetUnavailableReason ?? 'Target provider $targetName is unreachable or unavailable.';
      return BuildResult(
        status: BuildStatus.failure,
        log: 'Explicit build provider requested: $targetName\nStatus: Unavailable\nReason: $reason',
        duration: Duration.zero,
        errorMessage: 'Target build provider ($targetName) is unavailable: $reason',
      );
    }

    final isMobile = Platform.isAndroid || Platform.isIOS;
    final msg = isMobile
        ? 'No on-device or cloud build provider available.\n\n'
          'To build APKs:\n'
          '  1. Cloud Build: Ensure Nomad Cloud Build API is reachable\n'
          '  2. On-Device: Start the Termux companion daemon on 127.0.0.1:8089'
        : 'No build provider available on this host. Ensure JDK 17/21 and Android SDK are configured or Cloud Build is online.';

    return BuildResult(
      status: BuildStatus.failure,
      log: msg,
      duration: Duration.zero,
      errorMessage: isMobile
          ? 'On-device companion agent required: Start the Termux daemon on 127.0.0.1:8089 to build on phone.'
          : 'Workstation build host required: Configure JDK and Android SDK or start the companion agent.',
    );
  }

  @override
  void cancel() {}
}

/// Coordinates multiple [BuildProvider] backends and automatically selects
/// the best available provider based on runtime capabilities or explicit targeting.
class BuildOrchestrator implements BuildProvider {
  final List<BuildProvider> providers;
  BuildProvider? _activeProvider;
  bool _isCancelled = false;

  BuildOrchestrator({required this.providers}) {
    if (providers.isEmpty) {
      throw ArgumentError('BuildOrchestrator requires at least one BuildProvider.');
    }
  }

  /// Probes registered providers matching [targetType] (or all in priority order if null)
  /// and returns the first available one without silent cross-provider fallback.
  Future<BuildProvider> selectOptimalProvider([BuildProviderType? targetType]) async {
    final probed = <BuildCapabilities>[];
    for (final provider in providers) {
      try {
        final caps = await provider.getCapabilities().timeout(const Duration(seconds: 3));
        probed.add(caps);

        if (targetType != null && caps.providerType != targetType) {
          continue;
        }

        if (caps.isAvailable) {
          return provider;
        } else if (targetType != null && caps.providerType == targetType) {
          // Explicit target requested but is unavailable -> do NOT fall back silently
          return UnavailableFallbackProvider(
            probedCapabilities: probed,
            explicitTarget: targetType,
            targetUnavailableReason: caps.unavailableReason,
          );
        }
      } catch (e) {
        final errCaps = BuildCapabilities(
          providerType: targetType ?? BuildProviderType.onDeviceCompanion,
          providerName: 'Provider Probe Error',
          isAvailable: false,
          unavailableReason: 'Capability check timed out or failed: $e',
        );
        probed.add(errCaps);

        if (targetType != null) {
          return UnavailableFallbackProvider(
            probedCapabilities: probed,
            explicitTarget: targetType,
            targetUnavailableReason: 'Failed to connect to $targetType: $e',
          );
        }
      }
    }
    return UnavailableFallbackProvider(
      probedCapabilities: probed,
      explicitTarget: targetType,
    );
  }

  @override
  Future<BuildCapabilities> getCapabilities() async {
    final selected = await selectOptimalProvider();
    return selected.getCapabilities();
  }

  @override
  Future<BuildResult> build(BuildRequest request) async {
    _isCancelled = false;
    final provider = await selectOptimalProvider(request.targetProviderType);
    _activeProvider = provider;

    if (_isCancelled) {
      provider.cancel();
      return const BuildResult(
        status: BuildStatus.cancelled,
        log: '',
        duration: Duration.zero,
        errorMessage: 'Build cancelled by user before execution',
      );
    }

    try {
      return await provider.build(request);
    } finally {
      _activeProvider = null;
    }
  }

  /// Helper method matching AndroidBuildService signature for seamless integration.
  Future<BuildResult> buildProject(EntityId projectId, [BuildProviderType? targetProviderType]) {
    return build(BuildRequest(projectId: projectId, targetProviderType: targetProviderType));
  }

  @override
  void cancel() {
    _isCancelled = true;
    _activeProvider?.cancel();
  }
}

