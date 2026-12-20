import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Result of an export operation via SAF.
class ExportResult {
  final bool success;
  final bool cancelled;
  final String message;
  final String? destinationUri;

  const ExportResult({
    required this.success,
    required this.cancelled,
    required this.message,
    this.destinationUri,
  });
}

/// Result of an install intent launch.
class InstallResult {
  final bool launched;
  final bool requiresPermission;
  final bool cancelled;
  final String message;

  const InstallResult({
    required this.launched,
    required this.requiresPermission,
    required this.cancelled,
    required this.message,
  });
}

/// Result of a share sheet invocation.
class ShareResult {
  final bool launched;
  final String message;

  const ShareResult({required this.launched, required this.message});
}

/// Abstract interface for platform-specific artifact delivery operations.
/// Allows testing with mock implementations.
abstract class ArtifactDeliveryService {
  /// Exports an artifact file to user-selected storage via SAF.
  /// [sourcePath] must be a valid file inside the artifact directory.
  /// [suggestedName] is the filename shown in the save dialog.
  Future<ExportResult> exportArtifact(String sourcePath, {String? suggestedName});

  /// Launches the Android native package installer for the given APK.
  /// Returns the outcome of the intent launch, NOT the installation result.
  Future<InstallResult> installPackage(String filePath);

  /// Opens the native Android share sheet for the given APK.
  Future<ShareResult> shareArtifact(String filePath, {String? title});

  /// Returns true if the app is permitted to install packages from unknown sources.
  Future<bool> canRequestPackageInstalls();

  /// Opens Android settings for the user to grant unknown-source install permission.
  Future<bool> openInstallPermissionSettings();
}

/// Android implementation of [ArtifactDeliveryService] using MethodChannel.
class AndroidArtifactDeliveryService implements ArtifactDeliveryService {
  static const _channel = MethodChannel('com.nomadlab.nomad_mobile/artifact_delivery');

  @override
  Future<ExportResult> exportArtifact(String sourcePath, {String? suggestedName}) async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'exportArtifact',
        {'sourcePath': sourcePath, 'suggestedName': suggestedName ?? 'app.apk'},
      );
      return ExportResult(
        success: result?['success'] as bool? ?? false,
        cancelled: result?['cancelled'] as bool? ?? false,
        message: result?['message'] as String? ?? 'Unknown result',
        destinationUri: result?['destinationUri'] as String?,
      );
    } on PlatformException catch (e) {
      return ExportResult(
        success: false,
        cancelled: false,
        message: e.message ?? 'Platform error during export',
      );
    } catch (e) {
      return ExportResult(
        success: false,
        cancelled: false,
        message: 'Unexpected error: $e',
      );
    }
  }

  @override
  Future<InstallResult> installPackage(String filePath) async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'installPackage',
        {'filePath': filePath},
      );
      return InstallResult(
        launched: result?['launched'] as bool? ?? false,
        requiresPermission: result?['requiresPermission'] as bool? ?? false,
        cancelled: result?['cancelled'] as bool? ?? false,
        message: result?['message'] as String? ?? 'Unknown result',
      );
    } on PlatformException catch (e) {
      return InstallResult(
        launched: false,
        requiresPermission: false,
        cancelled: false,
        message: e.message ?? 'Platform error during install',
      );
    } catch (e) {
      return InstallResult(
        launched: false,
        requiresPermission: false,
        cancelled: false,
        message: 'Unexpected error: $e',
      );
    }
  }

  @override
  Future<ShareResult> shareArtifact(String filePath, {String? title}) async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'shareArtifact',
        {'filePath': filePath, 'title': title ?? 'Share APK'},
      );
      return ShareResult(
        launched: result?['launched'] as bool? ?? false,
        message: result?['message'] as String? ?? 'Unknown result',
      );
    } on PlatformException catch (e) {
      return ShareResult(
        launched: false,
        message: e.message ?? 'Platform error during share',
      );
    } catch (e) {
      return ShareResult(
        launched: false,
        message: 'Unexpected error: $e',
      );
    }
  }

  @override
  Future<bool> canRequestPackageInstalls() async {
    try {
      return await _channel.invokeMethod<bool>('canRequestPackageInstalls') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> openInstallPermissionSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openInstallPermissionSettings') ?? false;
    } catch (_) {
      return false;
    }
  }
}
