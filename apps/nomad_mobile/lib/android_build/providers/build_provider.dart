import '../app_identity_settings.dart';
import 'package:nomad_core/nomad_core.dart';
import '../build_result.dart';

/// Distinct backend execution models for Android builds.
enum BuildProviderType {
  /// Executed on the local desktop workstation via native Gradle / AndroidBuildService.
  hostLocal,

  /// Executed on the mobile device via background Termux / Companion loopback agent.
  onDeviceCompanion,

  /// Executed remotely on an external cloud worker / CI runner.
  remoteRunner,

  /// Executed on a local-network Windows/macOS/Linux build server via HTTP API.
  localServer,
}

/// Capabilities and operational status of a [BuildProvider].
class BuildCapabilities {
  final BuildProviderType providerType;
  final String providerName;
  final bool isAvailable;
  final bool supportsCompose;
  final bool supportsOffline;
  final List<String> supportedJdkVersions;
  final String? unavailableReason;

  const BuildCapabilities({
    required this.providerType,
    required this.providerName,
    required this.isAvailable,
    this.supportsCompose = false,
    this.supportsOffline = false,
    this.supportedJdkVersions = const [],
    this.unavailableReason,
  });
}

/// Encapsulates all inputs required for an Android build execution.
class BuildRequest {
  final EntityId projectId;
  final String buildType; // 'debug' | 'release'
  final Duration timeout;
  final Map<String, String> environmentOverrides;
  final BuildProviderType? targetProviderType;
  final AppIdentitySettings? identitySettings;

  const BuildRequest({
    required this.projectId,
    this.buildType = 'debug',
    this.timeout = const Duration(minutes: 5),
    this.environmentOverrides = const {},
    this.targetProviderType,
    this.identitySettings,
  });
}

/// Distinct types of streaming build events.
enum BuildEventType {
  log,
  phaseChange,
  progress,
  error,
}

/// Real-time event emitted during long-running builds.
class BuildEvent {
  final EntityId projectId;
  final BuildEventType type;
  final String message;
  final double? progressPercent;
  final DateTime timestamp;

  BuildEvent({
    required this.projectId,
    required this.type,
    required this.message,
    this.progressPercent,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

/// Universal interface for all Android build execution backends.
abstract class BuildProvider {
  /// Returns the capabilities and readiness of this provider.
  Future<BuildCapabilities> getCapabilities();

  /// Starts building the requested project.
  Future<BuildResult> build(BuildRequest request);

  /// Cancels an in-progress build execution.
  void cancel();
}

