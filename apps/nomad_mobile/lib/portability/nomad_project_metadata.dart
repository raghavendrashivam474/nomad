import 'dart:convert';
import 'package:nomad_core/nomad_core.dart';

/// Represents the descriptor stored at the root of a Nomad ZIP archive (`nomad-project.json`).
class NomadProjectMetadata {
  static const String fileName = 'nomad-project.json';
  static const String formatIdentifier = 'nomad-project';
  static const int currentFormatVersion = 1;

  final String format;
  final int formatVersion;
  final String name;
  final ProjectType type;
  final String? entryPoint;

  const NomadProjectMetadata({
    this.format = formatIdentifier,
    this.formatVersion = currentFormatVersion,
    required this.name,
    required this.type,
    this.entryPoint,
  });

  /// Serializes metadata to JSON map.
  Map<String, dynamic> toJson() => {
        'format': format,
        'formatVersion': formatVersion,
        'project': {
          'name': name,
          'type': type.name,
          if (entryPoint != null) 'entryPoint': entryPoint,
        },
      };

  /// Serializes metadata to formatted JSON string.
  String toFormattedJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// Parses metadata from a JSON string. Returns null if invalid or unsupported.
  static NomadProjectMetadata? tryParse(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) return null;

      final format = decoded['format'] as String?;
      final version = decoded['formatVersion'] as int?;
      final projectMap = decoded['project'] as Map<String, dynamic>?;

      if (format != formatIdentifier || version == null || projectMap == null) {
        return null;
      }

      final name = projectMap['name'] as String?;
      final typeStr = projectMap['type'] as String?;
      final entryPoint = projectMap['entryPoint'] as String?;

      if (name == null || name.trim().isEmpty || typeStr == null) {
        return null;
      }

      ProjectType projectType;
      try {
        projectType = ProjectType.values.byName(typeStr.toLowerCase());
      } catch (_) {
        return null;
      }

      return NomadProjectMetadata(
        format: format ?? formatIdentifier,
        formatVersion: version,
        name: name.trim(),
        type: projectType,
        entryPoint: entryPoint?.trim(),
      );
    } catch (_) {
      return null;
    }
  }
}
