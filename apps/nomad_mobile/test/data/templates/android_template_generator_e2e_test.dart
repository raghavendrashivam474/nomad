import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_mobile/data/templates/android_starter_template.dart';
import 'package:nomad_mobile/data/templates/android_template.dart';
import 'package:nomad_mobile/data/templates/android_template_config.dart';
import 'package:nomad_mobile/data/templates/android_template_generator.dart';
import 'package:nomad_mobile/data/templates/web_template.dart';

void main() {
  group('AL-12 Comprehensive Template Integration', () {
    test('WebTemplate generation remains intact and untouched', () {
      final webFiles = WebTemplate.files;
      expect(webFiles.containsKey('index.html'), isTrue);
      expect(webFiles.containsKey('style.css'), isTrue);
      expect(webFiles.containsKey('script.js'), isTrue);
      expect(webFiles['index.html'], contains('<!DOCTYPE html>'));
    });

    test('Counter starter output is byte-identical to AL-11 AndroidTemplateConfig', () {
      final generatorFiles = AndroidTemplateGenerator.generate(
        template: AndroidStarterTemplate.counter,
        projectName: 'Nomad Lab',
      );

      final baselineFiles = AndroidTemplateConfig(
        appName: 'Nomad Lab',
        greetingText: 'Nomad Lab',
        includeCounterComponent: true,
      ).generateFiles();

      expect(generatorFiles.length, equals(baselineFiles.length));
      for (final entry in baselineFiles.entries) {
        expect(
          generatorFiles[entry.key],
          equals(entry.value),
          reason: 'Mismatch in file ${entry.key}',
        );
      }
    });

    test('All 5 templates generate complete, independent project trees', () {
      for (final template in AndroidStarterTemplate.values) {
        final files = AndroidTemplateGenerator.generate(
          template: template,
          projectName: 'TestApp',
        );

        // Core Gradle infrastructure present
        expect(files.containsKey('build.gradle.kts'), isTrue);
        expect(files.containsKey('settings.gradle.kts'), isTrue);
        expect(files.containsKey('gradle.properties'), isTrue);
        expect(files.containsKey('gradlew'), isTrue);
        expect(files.containsKey('gradlew.bat'), isTrue);
        expect(files.containsKey('gradle/wrapper/gradle-wrapper.jar'), isTrue);
        expect(files.containsKey('gradle/wrapper/gradle-wrapper.properties'), isTrue);
        expect(files.containsKey('app/build.gradle.kts'), isTrue);
        expect(files.containsKey('app/src/main/AndroidManifest.xml'), isTrue);
        expect(files.containsKey('app/src/main/res/values/strings.xml'), isTrue);

        // Settings gradle has valid project name
        expect(files['settings.gradle.kts'], contains('rootProject.name = "TestApp"'));

        // Manifest has valid app label
        expect(files['app/src/main/AndroidManifest.xml'], contains('android:label="TestApp"'));
      }
    });

    test('Each starter template has its own unique package namespace and directory', () {
      final templates = <AndroidStarterTemplate, String>{
        AndroidStarterTemplate.counter: 'com.nomad.lab',
        AndroidStarterTemplate.memo: 'com.nomad.memo',
        AndroidStarterTemplate.penny: 'com.nomad.penny',
        AndroidStarterTemplate.progress: 'com.nomad.progress',
        AndroidStarterTemplate.goodHours: 'com.nomad.goodhours',
      };

      for (final entry in templates.entries) {
        final files = AndroidTemplateGenerator.generate(
          template: entry.key,
          projectName: 'MyCustomProject',
        );

        final packagePath = entry.value.replaceAll('.', '/');
        final mainActivityPath = 'app/src/main/java/$packagePath/MainActivity.kt';

        expect(files.containsKey(mainActivityPath), isTrue,
            reason: 'Missing MainActivity for ${entry.key} at $mainActivityPath');

        final gradle = files['app/build.gradle.kts']!;
        expect(gradle, contains('namespace = "${entry.value}"'));
        expect(gradle, contains('applicationId = "${entry.value}"'));

        // Counter has no material-icons-core, while all 4 starters include it
        if (entry.key == AndroidStarterTemplate.counter) {
          expect(gradle.contains('androidx.compose.material:material-icons-core'), isFalse);
        } else {
          expect(gradle.contains('androidx.compose.material:material-icons-core'), isTrue);
        }
      }
    });

    test('Templates are fully self-contained with no cross-package leak', () {
      final templatePackages = <String>[
        'com.nomad.memo',
        'com.nomad.penny',
        'com.nomad.progress',
        'com.nomad.goodhours',
      ];

      for (var i = 0; i < templatePackages.length; i++) {
        final currentPkg = templatePackages[i];
        final starter = AndroidStarterTemplate.values.firstWhere(
          (t) => t.name.toLowerCase() == currentPkg.split('.').last.toLowerCase() ||
                 (t == AndroidStarterTemplate.goodHours && currentPkg.contains('goodhours')),
        );

        final files = AndroidTemplateGenerator.generate(
          template: starter,
          projectName: 'Sample',
        );

        // Check that no other starter package is mentioned
        for (var j = 0; j < templatePackages.length; j++) {
          if (i == j) continue;
          final otherPkg = templatePackages[j];
          for (final f in files.entries) {
            expect(f.value.contains(otherPkg), isFalse,
                reason: '${starter.displayName} files leak references to $otherPkg');
          }
        }
      }
    });
  });
}
