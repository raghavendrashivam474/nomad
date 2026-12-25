import 'package:archive/archive.dart';

/// Security limits and validation policy for untrusted ZIP archives.
class ArchiveSecurityValidator {
  /// Maximum number of file entries permitted in a single archive.
  static const int maxEntryCount = 5000;

  /// Maximum allowed total uncompressed size (150 MB).
  static const int maxTotalUncompressedBytes = 150 * 1024 * 1024;

  /// Maximum allowed size for a single file entry (25 MB).
  static const int maxSingleFileBytes = 25 * 1024 * 1024;

  /// Maximum allowed compression ratio before flagging as a potential ZIP bomb (100:1).
  static const double maxCompressionRatio = 100.0;

  /// Maximum directory nesting depth permitted.
  static const int maxDirectoryDepth = 16;

  /// File patterns considered potentially sensitive (triggers user warning, not fatal).
  static final List<RegExp> sensitiveFilePatterns = [
    RegExp(r'(^|/)\.env(\..+)?$', caseSensitive: false),
    RegExp(r'\.(keystore|jks|p12|pfx|key|pem|id_rsa)$', caseSensitive: false),
    RegExp(r'(^|/)credentials\.json$', caseSensitive: false),
    RegExp(r'(^|/)google-services\.json$', caseSensitive: false),
  ];

  /// Validates a single entry path against Zip Slip (directory traversal) vulnerabilities.
  ///
  /// Returns a clean relative path if safe, or `null` if the path is malicious or invalid.
  static String? sanitizeEntryPath(String rawPath) {
    if (rawPath.isEmpty || rawPath.contains('\x00')) {
      return null;
    }

    // Replace Windows backslashes with forward slashes
    var normalized = rawPath.replaceAll(r'\', '/');

    // Reject absolute paths
    if (normalized.startsWith('/') || RegExp(r'^[a-zA-Z]:').hasMatch(normalized)) {
      return null;
    }

    // Normalize path segments and reject traversal
    final parts = normalized.split('/');
    final cleanParts = <String>[];

    for (final part in parts) {
      final trimmed = part.trim();
      if (trimmed.isEmpty || trimmed == '.') continue;
      if (trimmed == '..') {
        // Zip Slip attempt!
        return null;
      }
      cleanParts.add(trimmed);
    }

    if (cleanParts.isEmpty) return null;
    if (cleanParts.length > maxDirectoryDepth) return null;

    return cleanParts.join('/');
  }

  /// Checks if an entry path matches any known sensitive file pattern.
  static bool isSensitiveFile(String sanitizedPath) {
    for (final pattern in sensitiveFilePatterns) {
      if (pattern.hasMatch(sanitizedPath)) {
        return true;
      }
    }
    return false;
  }

  /// Performs full security scan over an [Archive].
  ///
  /// Returns null if completely safe, or a description of the security violation.
  static String? validateArchive(Archive archive) {
    if (archive.length > maxEntryCount) {
      return 'Archive exceeds entry limit (found ${archive.length} entries, max is $maxEntryCount).';
    }

    int totalUncompressed = 0;
    int totalCompressed = 0;

    for (final file in archive) {
      final sanitized = sanitizeEntryPath(file.name);
      if (sanitized == null && file.name.trim().isNotEmpty && file.name != '/') {
        return 'Malicious or invalid path detected in archive: ${file.name} (Zip Slip blocked).';
      }

      // Check single file size
      if (file.size > maxSingleFileBytes) {
        return 'File ${file.name} exceeds maximum file size limit of 25 MB (${(file.size / (1024 * 1024)).toStringAsFixed(1)} MB).';
      }

      totalUncompressed += file.size;
      totalCompressed += (file.rawContent?.length ?? file.size);

      if (totalUncompressed > maxTotalUncompressedBytes) {
        return 'Archive uncompressed size exceeds maximum limit of 150 MB (Zip Bomb protection).';
      }
    }

    // Compression ratio check
    if (totalCompressed > 0 && totalUncompressed > 5 * 1024 * 1024) {
      final ratio = totalUncompressed / totalCompressed;
      if (ratio > maxCompressionRatio) {
        return 'Suspicious compression ratio ($ratio:1) detected. Import aborted for security.';
      }
    }

    return null;
  }
}
