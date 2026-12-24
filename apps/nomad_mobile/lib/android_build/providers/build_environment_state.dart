import 'package:flutter/foundation.dart';
import '../../data/repositories/build_settings_repository.dart';
import 'build_provider.dart';

/// Lightweight reactive state holder for the active build environment.
///
/// Responsibilities (narrow):
/// - Maintain the currently selected [BuildProviderType] in memory.
/// - Publish selection changes to listening widgets.
/// - Coordinate with [BuildSettingsRepository] for persistence.
///
/// Does NOT own provider instances, credentials, health checks, or HTTP clients.
class BuildEnvironmentState extends ChangeNotifier {
  final BuildSettingsRepository _repository;
  BuildProviderType _activeProvider;
  bool _isSaving = false;

  BuildEnvironmentState({
    required BuildSettingsRepository repository,
    BuildProviderType initialProvider = BuildProviderType.remoteRunner,
  })  : _repository = repository,
        _activeProvider = initialProvider;

  /// The currently active build environment.
  BuildProviderType get activeProvider => _activeProvider;

  /// Whether a persistence operation is in progress.
  bool get isSaving => _isSaving;

  /// Loads the persisted selection from SQLite.
  /// Falls back to [BuildProviderType.remoteRunner] if none saved.
  Future<void> loadFromPersistence() async {
    try {
      final saved = await _repository.getSelectedEnvironment();
      if (saved != null && saved != _activeProvider) {
        _activeProvider = saved;
        notifyListeners();
      }
    } catch (_) {
      // Silently fall back to current in-memory value
    }
  }

  /// Switches the active build environment.
  ///
  /// Persistence is synchronous (awaited) before updating in-memory state
  /// to prevent race conditions where a user switches and immediately builds.
  Future<void> setActiveProvider(BuildProviderType type) async {
    if (type == _activeProvider) return;

    _isSaving = true;
    notifyListeners();

    try {
      // 1. Persist to SQLite FIRST (deterministic)
      await _repository.saveSelectedEnvironment(type);

      // 2. Update in-memory state AFTER persistence confirms
      _activeProvider = type;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}