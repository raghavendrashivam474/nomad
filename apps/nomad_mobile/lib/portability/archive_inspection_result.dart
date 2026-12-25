import 'package:nomad_core/nomad_core.dart';
import 'nomad_project_metadata.dart';

/// Describes the outcome of inspecting an untrusted ZIP archive before extraction.
class ArchiveInspectionResult {
  /// Whether the archive is recognized as a structured Nomad project archive (Type A).
  final bool isNomadArchive;

  /// Parsed Nomad metadata if [isNomadArchive] is true.
  final NomadProjectMetadata? nomadMetadata;

  /// Confidently detected or proposed project type (web or android).
  final ProjectType? detectedType;

  /// Whether the project type is ambiguous and requires user selection.
  final bool isAmbiguous;

  /// Suggested project name derived from metadata, enclosing directory, or ZIP filename.
  final String suggestedName;

  /// Detected root directory prefix inside the archive (e.g. 'my-app/' or empty if root-level).
  final String rootPrefix;

  /// Total count of valid file entries inside the archive.
  final int fileCount;

  /// Total uncompressed byte size of all entries.
  final int uncompressedByteSize;

  /// Non-fatal warnings (e.g. sensitive files like .env or .keystore detected).
  final List<String> warnings;

  /// Fatal security violation or corruption error preventing import.
  final String? securityError;

  const ArchiveInspectionResult({
    required this.isNomadArchive,
    this.nomadMetadata,
    this.detectedType,
    required this.isAmbiguous,
    required this.suggestedName,
    required this.rootPrefix,
    required this.fileCount,
    required this.uncompressedByteSize,
    this.warnings = const [],
    this.securityError,
  });

  /// Whether the archive passed all safety checks and is eligible for import.
  bool get isValid => securityError == null && fileCount > 0;

  /// Formatted uncompressed size string.
  String get formattedSize {
    if (uncompressedByteSize < 1024 * 1024) {
      return '${(uncompressedByteSize / 1024).toStringAsFixed(1)} KB';
    }
    return '${(uncompressedByteSize / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}
