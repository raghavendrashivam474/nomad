import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/app_identity_settings.dart';

void main() {
  group('AppIdentitySettings Default & Normalization', () {
    test('derives default display name and safe APK filename from project name', () {
      const pid = EntityId('proj-1');
      final settings = AppIdentitySettings.defaultForProject(
        projectId: pid,
        projectName: 'Penny',
      );

      expect(settings.projectId, equals(pid));
      expect(settings.displayName, equals('Penny'));
      expect(settings.apkFileName, equals('Penny.apk'));
      expect(settings.isSynced, isTrue);
    });

    test('normalizes multi-word display name to PascalCase APK filename', () {
      expect(AppIdentitySettings.normalizeToApkFilename('My Expenses'), equals('MyExpenses.apk'));
      expect(AppIdentitySettings.normalizeToApkFilename('good hours tracker'), equals('GoodHoursTracker.apk'));
      expect(AppIdentitySettings.normalizeToApkFilename('Counter Demo'), equals('CounterDemo.apk'));
    });

    test('handles existing .apk extension and special characters safely', () {
      expect(AppIdentitySettings.normalizeToApkFilename('custom_app.apk'), equals('Custom_app.apk'));
      expect(AppIdentitySettings.normalizeToApkFilename('Test:App/Illegal'), equals('TestAppIllegal.apk'));
      expect(AppIdentitySettings.normalizeToApkFilename('   '), equals('app-debug.apk'));
    });
  });

  group('AppIdentitySettings Synchronization Logic', () {
    test('updates APK filename automatically when synchronized', () {
      const pid = EntityId('proj-penny');
      var settings = AppIdentitySettings.defaultForProject(
        projectId: pid,
        projectName: 'Penny',
      );

      expect(settings.displayName, 'Penny');
      expect(settings.apkFileName, 'Penny.apk');
      expect(settings.isSynced, isTrue);

      settings = settings.withDisplayName('My Expenses');
      expect(settings.displayName, 'My Expenses');
      expect(settings.apkFileName, 'MyExpenses.apk');
      expect(settings.isSynced, isTrue);
    });

    test('preserves custom APK filename and turns off sync on manual edit', () {
      const pid = EntityId('proj-penny');
      var settings = AppIdentitySettings.defaultForProject(
        projectId: pid,
        projectName: 'Penny',
      );

      // User manually edits APK filename
      settings = settings.withApkFileName('PennyRelease_v1.0.apk');
      expect(settings.apkFileName, 'PennyRelease_v1.0.apk');
      expect(settings.isSynced, isFalse);

      // User subsequently changes display name -> APK filename must NOT change
      settings = settings.withDisplayName('Penny Budget');
      expect(settings.displayName, 'Penny Budget');
      expect(settings.apkFileName, 'PennyRelease_v1.0.apk');
      expect(settings.isSynced, isFalse);
    });

    test('re-enabling sync updates APK filename immediately', () {
      const pid = EntityId('proj-1');
      var settings = const AppIdentitySettings(
        projectId: pid,
        displayName: 'Super App',
        apkFileName: 'custom.apk',
        isSynced: false,
      );

      // Re-enable sync
      settings = settings.copyWith(isSynced: true).withDisplayName(settings.displayName);
      expect(settings.isSynced, isTrue);
      expect(settings.apkFileName, 'SuperApp.apk');
    });
  });

  group('AppIdentitySettings Validation', () {
    test('display name validation accepts valid names with Unicode and spaces', () {
      expect(AppIdentitySettings.validateDisplayName('My Expenses'), isNull);
      expect(AppIdentitySettings.validateDisplayName('Nomad 📊'), isNull);
      expect(AppIdentitySettings.validateDisplayName('Café App'), isNull);
    });

    test('display name validation rejects empty strings, excessive length, and control chars', () {
      expect(AppIdentitySettings.validateDisplayName(''), isNotNull);
      expect(AppIdentitySettings.validateDisplayName('   '), isNotNull);
      expect(AppIdentitySettings.validateDisplayName(null), isNotNull);
      expect(AppIdentitySettings.validateDisplayName('A' * 51), isNotNull);
      expect(AppIdentitySettings.validateDisplayName('Bad\x00Name'), isNotNull);
    });

    test('APK filename validation enforces .apk, blocks directory traversal and separators', () {
      expect(AppIdentitySettings.validateApkFileName('MyExpenses.apk'), isNull);
      expect(AppIdentitySettings.validateApkFileName('app-debug.apk'), isNull);
      expect(AppIdentitySettings.validateApkFileName('app_1.0.apk'), isNull);

      // Illegal cases
      expect(AppIdentitySettings.validateApkFileName(''), isNotNull);
      expect(AppIdentitySettings.validateApkFileName(null), isNotNull);
      expect(AppIdentitySettings.validateApkFileName('app.zip'), isNotNull);
      expect(AppIdentitySettings.validateApkFileName('.apk'), isNotNull);
      expect(AppIdentitySettings.validateApkFileName('../app.apk'), isNotNull);
      expect(AppIdentitySettings.validateApkFileName('sub/app.apk'), isNotNull);
      expect(AppIdentitySettings.validateApkFileName(r'sub\app.apk'), isNotNull);
      expect(AppIdentitySettings.validateApkFileName('bad:name*.apk'), isNotNull);
    });

    test('escapeForManifestXml escapes XML characters safely', () {
      expect(
        AppIdentitySettings.escapeForManifestXml('Tom & Jerry <Beta> "Fast"'),
        equals('Tom &amp; Jerry &lt;Beta&gt; &quot;Fast&quot;'),
      );
    });
  });

  group('AppIdentitySettings Serialization', () {
    test('toMap and fromMap roundtrip cleanly', () {
      const original = AppIdentitySettings(
        projectId: EntityId('p-99'),
        displayName: 'Budget Planner',
        apkFileName: 'BudgetPlanner.apk',
        isSynced: false,
      );

      final map = original.toMap();
      final restored = AppIdentitySettings.fromMap(map);

      expect(restored, equals(original));
      expect(restored.projectId.value, 'p-99');
      expect(restored.displayName, 'Budget Planner');
      expect(restored.apkFileName, 'BudgetPlanner.apk');
      expect(restored.isSynced, isFalse);
    });
  });
}
