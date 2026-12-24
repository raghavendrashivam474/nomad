import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure storage for the local build server authentication token.
///
/// Uses Android Keystore (Android) / Keychain (iOS) via
/// flutter_secure_storage. The token is never stored in plaintext
/// SQLite, SharedPreferences, or any unprotected location.
///
/// This class is intentionally narrow: it manages exactly one
/// credential for exactly one provider. It does not interact with
/// Codespaces token storage or CloudBuildConfig.authToken.
class LocalServerSecureStorage {
  static const _tokenKey = 'local_build_server_auth_token';

  final FlutterSecureStorage _storage;

  LocalServerSecureStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  /// Reads the stored token, or null if none exists.
  Future<String?> readToken() async {
    try {
      return await _storage.read(key: _tokenKey);
    } catch (_) {
      return null;
    }
  }

  /// Persists the token securely.
  Future<void> writeToken(String token) async {
    if (token.trim().isEmpty) {
      await deleteToken();
      return;
    }
    await _storage.write(key: _tokenKey, value: token.trim());
  }

  /// Removes the stored token.
  Future<void> deleteToken() async {
    await _storage.delete(key: _tokenKey);
  }

  /// Returns true if a non-empty token is stored.
  Future<bool> hasToken() async {
    final token = await readToken();
    return token != null && token.isNotEmpty;
  }
}
