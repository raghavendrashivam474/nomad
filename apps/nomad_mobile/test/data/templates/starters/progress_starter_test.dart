import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_mobile/data/templates/android_starter_template.dart';
import 'package:nomad_mobile/data/templates/android_template_generator.dart';
import 'package:nomad_mobile/data/templates/starters/progress_starter.dart';

void main() {
  group('ProgressStarter', () {
    test('provides all 4 Kotlin source files', () {
      expect(ProgressStarter.kotlinFiles.keys, containsAll(<String>[
        'MainActivity.kt',
        'LearningModels.kt',
        'ProgressStore.kt',
        'ProgressApp.kt',
      ]));
      expect(ProgressStarter.kotlinFiles.length, equals(4));
    });

    test('every Kotlin file is non-empty and declares the progress package', () {
      for (final entry in ProgressStarter.kotlinFiles.entries) {
        expect(entry.value.trim().isNotEmpty, isTrue,
            reason: '${entry.key} is empty');
        expect(entry.value.startsWith('package com.nomad.progress'), isTrue,
            reason: '${entry.key} does not declare the progress package');
      }
    });

    test('ProgressStore persists via SharedPreferences and seeds sample goals/sessions', () {
      final store = ProgressStarter.kotlinFiles['ProgressStore.kt']!;
      expect(store, contains('getSharedPreferences'));
      expect(store, contains('JSONArray'));
      expect(store, contains('JSONObject'));
      expect(store, contains('Kotlin & Jetpack Compose'));
      expect(store, contains('System Design & Architecture'));
    });

    test('UI covers dashboard, goals, milestones, and study session logger', () {
      final app = ProgressStarter.kotlinFiles['ProgressApp.kt']!;
      expect(app, contains('DashboardCard'));
      expect(app, contains('GoalCard'));
      expect(app, contains('SessionRow'));
      expect(app, contains('GoalEditorSheet'));
      expect(app, contains('SessionLoggerSheet'));
      expect(app, contains('LinearProgressIndicator'));
    });

    test('uses no external database dependencies', () {
      for (final entry in ProgressStarter.kotlinFiles.entries) {
        expect(entry.value.contains('room'), isFalse);
        expect(entry.value.contains('sqldelight'), isFalse);
      }
    });
  });

  group('AndroidTemplateGenerator — Progress Integration', () {
    final files = AndroidTemplateGenerator.generate(
      template: AndroidStarterTemplate.progress,
      projectName: 'My Skill Tracker',
    );

    test('places all Progress Kotlin sources under com.nomad.progress', () {
      expect(files.containsKey('app/src/main/java/com/nomad/progress/MainActivity.kt'), isTrue);
      expect(files.containsKey('app/src/main/java/com/nomad/progress/LearningModels.kt'), isTrue);
      expect(files.containsKey('app/src/main/java/com/nomad/progress/ProgressStore.kt'), isTrue);
      expect(files.containsKey('app/src/main/java/com/nomad/progress/ProgressApp.kt'), isTrue);
    });

    test('gradle and manifest are customized for progress', () {
      final gradle = files['app/build.gradle.kts']!;
      expect(gradle, contains('namespace = "com.nomad.progress"'));
      expect(gradle, contains('applicationId = "com.nomad.progress"'));
      expect(files['app/src/main/AndroidManifest.xml'], contains('android:label="My Skill Tracker"'));
      expect(files['settings.gradle.kts'], contains('MySkillTracker'));
    });

    test('progress is isolated from other templates', () {
      for (final entry in files.entries) {
        expect(entry.value.contains('com.nomad.memo'), isFalse);
        expect(entry.value.contains('com.nomad.penny'), isFalse);
        expect(entry.value.contains('com.nomad.goodhours'), isFalse);
      }
    });
  });
}
