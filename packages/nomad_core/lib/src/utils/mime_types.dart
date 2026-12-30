/// Canonical MIME-type resolution for Nomad file extensions
/// (NEQ-02 / CP-003, finding RD-002).
///
/// Single authoritative extension-to-MIME table, replacing the two
/// duplicated mappings that previously lived in nomad_mobile:
/// - the project file server map (charset-aware text types, images), and
/// - the terminal dispatcher map (fonts, documents, archives, media, wasm).
///
/// Overlapping entries had identical values in both sources, so this union
/// is behavior-preserving for every previously mapped extension.
///
/// Two entry points match the two call conventions that previously existed:
/// - [resolve] accepts a filename or path and requires a dot-separated
///   extension, matching the former `MimeTypeResolver` exactly.
/// - [forExtension] accepts a bare, dot-free extension, matching the former
///   `_guessMime` helper in the terminal dispatcher exactly.
///
/// Both return [fallback] for unknown, empty, or missing extensions.
class NomadMimeTypes {
  NomadMimeTypes._();

  /// MIME type returned for unknown or missing extensions.
  static const String fallback = 'application/octet-stream';

  static const Map<String, String> _types = {
    // Text, markup, code and data (charset-aware, from the server map).
    'html': 'text/html; charset=utf-8',
    'htm': 'text/html; charset=utf-8',
    'css': 'text/css; charset=utf-8',
    'js': 'application/javascript; charset=utf-8',
    'mjs': 'application/javascript; charset=utf-8',
    'json': 'application/json; charset=utf-8',
    'txt': 'text/plain; charset=utf-8',
    // Images.
    'svg': 'image/svg+xml',
    'png': 'image/png',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'gif': 'image/gif',
    'webp': 'image/webp',
    'ico': 'image/x-icon',
    // Fonts (from the terminal dispatcher map).
    'woff': 'font/woff',
    'woff2': 'font/woff2',
    'ttf': 'font/ttf',
    // Documents, archives, media and binaries.
    'pdf': 'application/pdf',
    'zip': 'application/zip',
    'mp3': 'audio/mpeg',
    'mp4': 'video/mp4',
    'wasm': 'application/wasm',
  };

  /// Resolves the MIME type for a filename or path.
  ///
  /// The extension is taken from the final dot-separated segment,
  /// case-insensitively. Names without a dot, degenerate dots, and unknown
  /// extensions all return [fallback], exactly as the resolver this
  /// replaces did.
  static String resolve(String pathOrFilename) {
    final normalized = pathOrFilename.trim().toLowerCase();
    final dotIndex = normalized.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == normalized.length - 1) {
      return fallback;
    }
    final ext = normalized.substring(dotIndex + 1);
    return _types[ext] ?? fallback;
  }

  /// Resolves the MIME type for a bare, dot-free file extension.
  ///
  /// Callers extract the extension themselves (for example, the terminal
  /// dispatcher splits the filename and lowercases the final segment).
  /// Unknown or empty extensions return [fallback], exactly as the
  /// `_guessMime` helper this replaces did.
  static String forExtension(String extension) {
    final ext = extension.trim().toLowerCase();
    return _types[ext] ?? fallback;
  }
}
