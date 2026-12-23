import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_mobile/data/templates/android_starter_template.dart';
import 'package:nomad_mobile/data/templates/android_template_config.dart';
import 'package:nomad_mobile/data/templates/android_template_generator.dart';

void main() {
  group('AndroidTemplateGenerator — Counter (AL-11 regression)', () {
    test('counter output is byte-identical to AL-11 AndroidTemplateConfig',
        () {
      final legacy = const AndroidTemplateConfig(
        appName: 'My Counter',
        greetingText: 'My Counter',
        includeCounterComponent: true,
      ).generateFiles();
      final generated = AndroidTemplateGenerator.generate(
        template: AndroidStarterTemplate.counter,
        projectName: 'My Counter',
      );
      expect(generated, equals(legacy));
    });

    test('counter does not gain new dependencies', () {
      final files = AndroidTemplateGenerator.generate(
        template: AndroidStarterTemplate.counter,
        projectName: 'Counter App',
      );
      expect(files['app/build.gradle.kts'],
          isNot(contains('material-icons-core')));
    });
  });

  group('AndroidTemplateGenerator — Memo', () {
    final files = AndroidTemplateGenerator.generate(
      template: AndroidStarterTemplate.memo,
      projectName: 'My Notes App',
    );

    test('places all Memo Kotlin sources under the memo package', () {
      expect(
          files.containsKey('app/src/main/java/com/nomad/memo/MainActivity.kt'),
          isTrue);
      expect(
          files.containsKey('app/src/main/java/com/nomad/memo/Note.kt'),
          isTrue);
      expect(
          files.containsKey('app/src/main/java/com/nomad/memo/NoteStore.kt'),
          isTrue);
      expect(
          files.containsKey('app/src/main/java/com/nomad/memo/MemoApp.kt'),
          isTrue);
      // The default lab MainActivity must be gone.
      expect(
          files.containsKey(
              'app/src/main/java/com/nomad/lab/MainActivity.kt'),
          isFalse);
    });

    test('gradle is customized for the memo package and icons', () {
      final gradle = files['app/build.gradle.kts']!;
      expect(gradle, contains('namespace = "com.nomad.memo"'));
      expect(gradle, contains('applicationId = "com.nomad.memo"'));
      expect(gradle, contains('material-icons-core'));
      // Pinned toolchain remains untouched.
      expect(gradle, contains('compileSdk = 35'));
      expect(gradle, contains('minSdk = 24'));
    });

    test('manifest label uses the project name', () {
      expect(files['app/src/main/AndroidManifest.xml'],
          contains('android:label="My Notes App"'));
    });

    test('settings project name is sanitized', () {
      expect(files['settings.gradle.kts'], contains('MyNotesApp'));
    });

    test('every generated file is non-empty', () {
      for (final entry in files.entries) {
        expect(entry.value.trim().isNotEmpty, isTrue,
            reason: '${entry.key} is empty');
      }
    });

    test('memo project is independent of other templates', () {
      for (final entry in files.entries) {
        expect(entry.value.contains('com.nomad.penny'), isFalse);
        expect(entry.value.contains('com.nomad.progress'), isFalse);
        expect(entry.value.contains('com.nomad.goodhours'), isFalse);
      }
    });

    test('repeated generation produces identical independent copies', () {
      final a = AndroidTemplateGenerator.generate(
        template: AndroidStarterTemplate.memo,
        projectName: 'My Notes App',
      );
      final b = AndroidTemplateGenerator.generate(
        template: AndroidStarterTemplate.memo,
        projectName: 'My Notes App',
      );
      expect(a, equals(b));
    });

    test('different project names produce different labels', () {
      final other = AndroidTemplateGenerator.generate(
        template: AndroidStarterTemplate.memo,
        projectName: 'Second Copy',
      );
      expect(other['app/src/main/AndroidManifest.xml'],
          contains('android:label="Second Copy"'));
    });
  });
}
