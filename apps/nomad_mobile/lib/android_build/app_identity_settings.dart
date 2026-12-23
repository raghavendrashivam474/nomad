import 'package:nomad_core/nomad_core.dart';

/// Configurable application display name and APK artifact filename for a project.
class AppIdentitySettings {
  final EntityId projectId;
  final String displayName;
  final String apkFileName;
  final bool isSynced;

  const AppIdentitySettings({
    required this.projectId,
    required this.displayName,
    required this.apkFileName,
    this.isSynced = true,
  });

  /// Normalizes an arbitrary string into a safe APK filename ending with `.apk`.
  ///
  /// Example: "My Expenses" -> "MyExpenses.apk"
  /// Example: "Penny" -> "Penny.apk"
  static String normalizeToApkFilename(String input) {
    var trimmed = input.trim();
    if (trimmed.isEmpty) return 'app-debug.apk';

    // Strip extension if user typed it
    if (trimmed.toLowerCase().endsWith('.apk')) {
      trimmed = trimmed.substring(0, trimmed.length - 4);
    }

    // Replace invalid filesystem characters: < > : " / \ | ? * and ASCII control characters
    var cleaned = trimmed.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F\x7F]'), '');

    // Convert spaces to PascalCase or remove whitespace
    final words = cleaned.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return 'app-debug.apk';

    final buffer = StringBuffer();
    for (final word in words) {
      if (word.length == 1) {
        buffer.write(word.toUpperCase());
      } else {
        buffer.write(word[0].toUpperCase() + word.substring(1));
      }
    }

    final result = buffer.toString();
    return result.isEmpty ? 'app-debug.apk' : '$result.apk';
  }

  /// Validates an application display name.
  ///
  /// Returns null if valid, or an error description string if invalid.
  static String? validateDisplayName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Application display name cannot be empty.';
    }
    final trimmed = value.trim();
    if (trimmed.length > 50) {
      return 'Display name cannot exceed 50 characters.';
    }
    if (RegExp(r'[\x00-\x1F\x7F]').hasMatch(trimmed)) {
      return 'Display name contains invalid control characters.';
    }
    return null;
  }

  /// Validates an APK filename.
  ///
  /// Returns null if valid, or an error description string if invalid.
  static String? validateApkFileName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'APK filename cannot be empty.';
    }
    final trimmed = value.trim();
    if (trimmed.contains('/') || trimmed.contains(r'\')) {
      return 'APK filename must not contain directory separators.';
    }
    if (trimmed.contains('..')) {
      return 'Path traversal is not permitted.';
    }
    if (RegExp(r'[<>:"/\\|?*\x00-\x1F\x7F]').hasMatch(trimmed)) {
      return 'APK filename contains illegal filesystem characters.';
    }
    if (!trimmed.toLowerCase().endsWith('.apk')) {
      return 'APK filename must end with .apk';
    }
    final baseName = trimmed.substring(0, trimmed.length - 4).trim();
    if (baseName.isEmpty) {
      return 'APK filename must have a name before .apk';
    }
    if (trimmed.length > 100) {
      return 'APK filename cannot exceed 100 characters.';
    }
    return null;
  }

  /// Escapes display name for safe inclusion inside AndroidManifest.xml attribute values.
    /// Convenient getter returning XML-escaped display name for AndroidManifest.xml.
  String get escapedXmlDisplayName => escapeForManifestXml(displayName);

  static String escapeForManifestXml(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  /// Derives default synchronized settings from a project entity.
  factory AppIdentitySettings.defaultForProject({
    required EntityId projectId,
    required String projectName,
  }) {
    final cleanName = projectName.trim().isEmpty ? 'NomadApp' : projectName.trim();
    return AppIdentitySettings(
      projectId: projectId,
      displayName: cleanName,
      apkFileName: normalizeToApkFilename(cleanName),
      isSynced: true,
    );
  }

  /// Creates a copy with the display name updated. If [isSynced] is true,
  /// the [apkFileName] is automatically updated to the normalized filename.
  AppIdentitySettings withDisplayName(String newDisplayName) {
    final updatedDisplayName = newDisplayName;
    final updatedApk = isSynced
        ? normalizeToApkFilename(newDisplayName)
        : apkFileName;

    return copyWith(
      displayName: updatedDisplayName,
      apkFileName: updatedApk,
    );
  }

  /// Creates a copy with an independently customized APK filename,
  /// which by default turns off automatic synchronization.
  AppIdentitySettings withApkFileName(String newApkFileName, {bool? sync}) {
    return copyWith(
      apkFileName: newApkFileName,
      isSynced: sync ?? false,
    );
  }

  AppIdentitySettings copyWith({
    EntityId? projectId,
    String? displayName,
    String? apkFileName,
    bool? isSynced,
  }) {
    return AppIdentitySettings(
      projectId: projectId ?? this.projectId,
      displayName: displayName ?? this.displayName,
      apkFileName: apkFileName ?? this.apkFileName,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'project_id': projectId.value,
      'display_name': displayName,
      'apk_file_name': apkFileName,
      'is_synced': isSynced ? 1 : 0,
    };
  }

  factory AppIdentitySettings.fromMap(Map<String, dynamic> map) {
    return AppIdentitySettings(
      projectId: EntityId(map['project_id'] as String),
      displayName: map['display_name'] as String,
      apkFileName: map['apk_file_name'] as String,
      isSynced: (map['is_synced'] as int? ?? 1) == 1,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppIdentitySettings &&
          runtimeType == other.runtimeType &&
          projectId == other.projectId &&
          displayName == other.displayName &&
          apkFileName == other.apkFileName &&
          isSynced == other.isSynced;

  @override
  int get hashCode =>
      projectId.hashCode ^
      displayName.hashCode ^
      apkFileName.hashCode ^
      isSynced.hashCode;

  @override
  String toString() =>
      'AppIdentitySettings(projectId: ${projectId.value}, displayName: "$displayName", apkFileName: "$apkFileName", isSynced: $isSynced)';
}

