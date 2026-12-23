import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/app_identity_settings.dart';
import 'package:nomad_mobile/android_build/providers/build_provider.dart';
import 'package:nomad_mobile/data/database/app_database.dart';
import 'package:nomad_mobile/data/repositories/build_settings_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database db;
  late BuildSettingsRepository repository;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = await databaseFactory.openDatabase(inMemoryDatabasePath);
    await AppDatabase.createSchema(db);
    repository = BuildSettingsRepository(dbProvider: () async => db);
  });

  tearDown(() async {
    await db.close();
  });

  group('BuildSettingsRepository - Identity Settings', () {
    test('returns default settings when none saved in DB', () async {
      const pid = EntityId('proj-1');
      final settings = await repository.getIdentitySettings(
        pid,
        defaultProjectName: 'Penny',
      );

      expect(settings.projectId, pid);
      expect(settings.displayName, 'Penny');
      expect(settings.apkFileName, 'Penny.apk');
      expect(settings.isSynced, isTrue);
    });

    test('persists and loads custom identity settings correctly', () async {
      const pid = EntityId('proj-custom');
      const customSettings = AppIdentitySettings(
        projectId: pid,
        displayName: 'My Budget App',
        apkFileName: 'MyBudget_v1.apk',
        isSynced: false,
      );

      await repository.saveIdentitySettings(customSettings);

      final loaded = await repository.getIdentitySettings(
        pid,
        defaultProjectName: 'FallbackName',
      );

      expect(loaded.projectId, pid);
      expect(loaded.displayName, 'My Budget App');
      expect(loaded.apkFileName, 'MyBudget_v1.apk');
      expect(loaded.isSynced, isFalse);
    });

    test('isolated per project: settings for project A do not leak to project B', () async {
      const pidA = EntityId('proj-a');
      const pidB = EntityId('proj-b');

      const settingsA = AppIdentitySettings(
        projectId: pidA,
        displayName: 'Custom A',
        apkFileName: 'CustomA.apk',
        isSynced: false,
      );

      await repository.saveIdentitySettings(settingsA);

      final loadedB = await repository.getIdentitySettings(
        pidB,
        defaultProjectName: 'Project B',
      );

      expect(loadedB.displayName, 'Project B');
      expect(loadedB.apkFileName, 'ProjectB.apk');
      expect(loadedB.isSynced, isTrue);
    });
  });

  group('BuildSettingsRepository - Environment Selection', () {
    test('returns null when no environment has been selected', () async {
      final env = await repository.getSelectedEnvironment();
      expect(env, isNull);
    });

    test('persists and retrieves selected build environment', () async {
      await repository.saveSelectedEnvironment(BuildProviderType.remoteRunner);
      var env = await repository.getSelectedEnvironment();
      expect(env, equals(BuildProviderType.remoteRunner));

      await repository.saveSelectedEnvironment(BuildProviderType.hostLocal);
      env = await repository.getSelectedEnvironment();
      expect(env, equals(BuildProviderType.hostLocal));
    });
  });
}
