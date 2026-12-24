/// Configuration model for the local-network build server.
///
/// Endpoint and timeout are persisted in SQLite (non-sensitive).
/// The authentication token is persisted separately via platform
/// secure storage (Android Keystore / iOS Keychain) and is never
/// stored in this object beyond the lifetime of a single operation.
class LocalBuildServerConfig {
  /// The base URL of the local build server (e.g. http://172.16.36.230:8000).
  final Uri? endpoint;

  /// Connection and request timeout in seconds.
  final int timeoutSeconds;

  /// Whether a token is available in secure storage.
  /// The actual token value is never held in this model.
  final bool hasToken;

  const LocalBuildServerConfig({
    this.endpoint,
    this.timeoutSeconds = 30,
    this.hasToken = false,
  });

  /// True when both endpoint and token are configured.
  bool get isConfigured => endpoint != null && hasToken;

  LocalBuildServerConfig copyWith({
    Uri? endpoint,
    int? timeoutSeconds,
    bool? hasToken,
  }) {
    return LocalBuildServerConfig(
      endpoint: endpoint ?? this.endpoint,
      timeoutSeconds: timeoutSeconds ?? this.timeoutSeconds,
      hasToken: hasToken ?? this.hasToken,
    );
  }

  @override
  String toString() =>
      'LocalBuildServerConfig(endpoint: $endpoint, '
      'timeout: ${timeoutSeconds}s, hasToken: $hasToken)';
}
