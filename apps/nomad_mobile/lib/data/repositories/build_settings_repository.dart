import 'package:nomad_core/nomad_core.dart';
import 'package:sqflite/sqflite.dart';
import '../../android_build/app_identity_settings.dart';
import '../../android_build/providers/build_provider.dart';
import '../database/app_database.dart';

/// Repository responsible for persisting project-specific App Identity
/// and developer-selected Build Environment preferences.
class BuildSettingsRepository {
  final Future<Database> Function() _dbProvider;
  static const String _keySelectedEnvironment = 'selected_build_environment';
  static const String _keyLocalServerUrl = 'local_build_server_url';
  static const String _keyLocalServerTimeout = 'local_build_server_timeout';

  BuildSettingsRepository({Future<Database> Function()? dbProvider})
      : _dbProvider = dbProvider ?? (() => AppDatabase.database);

  /// Retrieves [AppIdentitySettings] for [projectId].
  ///
  /// If no custom settings were previously saved, returns the default
  /// synchronized settings derived from [defaultProjectName].
  Future<AppIdentitySettings> getIdentitySettings(
    EntityId projectId, {
    required String defaultProjectName,
  }) async {
    final db = await _dbProvider();
    final rows = await db.query(
      AppDatabase.tableAppIdentitySettings,
      where: '${AppDatabase.columnIdentityProjectId} = ?',
      whereArgs: [projectId.value],
      limit: 1,
    );

    if (rows.isEmpty) {
      return AppIdentitySettings.defaultForProject(
        projectId: projectId,
        projectName: defaultProjectName,
      );
    }

    return AppIdentitySettings.fromMap(rows.first);
  }

  /// Persists [AppIdentitySettings] for a project.
  Future<void> saveIdentitySettings(AppIdentitySettings settings) async {
    final db = await _dbProvider();
    await db.insert(
      AppDatabase.tableAppIdentitySettings,
      settings.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Deletes stored identity settings for [projectId] if any exist.
  Future<void> deleteIdentitySettings(EntityId projectId) async {
    final db = await _dbProvider();
    await db.delete(
      AppDatabase.tableAppIdentitySettings,
      where: '${AppDatabase.columnIdentityProjectId} = ?',
      whereArgs: [projectId.value],
    );
  }

  /// Retrieves the developer's manually selected build environment.
  /// Returns null if none was explicitly configured.
  Future<BuildProviderType?> getSelectedEnvironment() async {
    final db = await _dbProvider();
    final rows = await db.query(
      AppDatabase.tableBuildEnvironmentSettings,
      where: '${AppDatabase.columnEnvKey} = ?',
      whereArgs: [_keySelectedEnvironment],
      limit: 1,
    );

    if (rows.isEmpty) return null;
    final value = rows.first[AppDatabase.columnEnvValue] as String?;
    if (value == null) return null;

    try {
      return BuildProviderType.values.byName(value);
    } catch (_) {
      return null;
    }
  }

  /// Persists the developer's manually selected build environment.
  Future<void> saveSelectedEnvironment(BuildProviderType type) async {
    final db = await _dbProvider();
    await db.insert(
      AppDatabase.tableBuildEnvironmentSettings,
      {
        AppDatabase.columnEnvKey: _keySelectedEnvironment,
        AppDatabase.columnEnvValue: type.name,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- Local Build Server configuration (MS-AL13.1) ----

  /// Retrieves the persisted local build server URL, or null if unconfigured.
  Future<String?> getLocalServerUrl() async {
    final db = await _dbProvider();
    final rows = await db.query(
      AppDatabase.tableBuildEnvironmentSettings,
      where: 'key = ?',
      whereArgs: [_keyLocalServerUrl],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first[AppDatabase.columnEnvValue] as String?;
  }

  /// Persists the local build server URL.
  Future<void> saveLocalServerUrl(String url) async {
    final db = await _dbProvider();
    await db.insert(
      AppDatabase.tableBuildEnvironmentSettings,
      {
        AppDatabase.columnEnvKey: _keyLocalServerUrl,
        AppDatabase.columnEnvValue: url,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Retrieves the persisted local build server timeout in seconds.
  Future<int> getLocalServerTimeout() async {
    final db = await _dbProvider();
    final rows = await db.query(
      AppDatabase.tableBuildEnvironmentSettings,
      where: 'key = ?',
      whereArgs: [_keyLocalServerTimeout],
      limit: 1,
    );
    if (rows.isEmpty) return 300;
    final value = rows.first[AppDatabase.columnEnvValue] as String?;
    return int.tryParse(value ?? '') ?? 300;
  }

  /// Persists the local build server timeout in seconds.
  Future<void> saveLocalServerTimeout(int seconds) async {
    final db = await _dbProvider();
    await db.insert(
      AppDatabase.tableBuildEnvironmentSettings,
      {
        AppDatabase.columnEnvKey: _keyLocalServerTimeout,
        AppDatabase.columnEnvValue: seconds.toString(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Removes all local build server configuration from SQLite.
  /// Note: the authentication token is stored separately in secure storage.
  Future<void> clearLocalServerConfig() async {
    final db = await _dbProvider();
    await db.delete(
      AppDatabase.tableBuildEnvironmentSettings,
      where: 'key IN (?, ?)',
      whereArgs: [_keyLocalServerUrl, _keyLocalServerTimeout],
    );
  }

}

