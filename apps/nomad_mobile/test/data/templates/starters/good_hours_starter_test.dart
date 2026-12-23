import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_mobile/data/templates/android_starter_template.dart';
import 'package:nomad_mobile/data/templates/android_template_generator.dart';
import 'package:nomad_mobile/data/templates/starters/good_hours_starter.dart';

void main() {
  group('GoodHoursStarter', () {
    test('provides all 4 Kotlin source files', () {
      expect(GoodHoursStarter.kotlinFiles.keys, containsAll(<String>[
        'MainActivity.kt',
        'VolunteerModels.kt',
        'VolunteerStore.kt',
        'GoodHoursApp.kt',
      ]));
      expect(GoodHoursStarter.kotlinFiles.length, equals(4));
    });

    test('every Kotlin file is non-empty and declares the goodhours package', () {
      for (final entry in GoodHoursStarter.kotlinFiles.entries) {
        expect(entry.value.trim().isNotEmpty, isTrue,
            reason: '${entry.key} is empty');
        expect(entry.value.startsWith('package com.nomad.goodhours'), isTrue,
            reason: '${entry.key} does not declare the goodhours package');
      }
    });

    test('VolunteerStore persists via SharedPreferences and seeds sample opportunities/records', () {
      final store = GoodHoursStarter.kotlinFiles['VolunteerStore.kt']!;
      expect(store, contains('getSharedPreferences'));
      expect(store, contains('JSONArray'));
      expect(store, contains('JSONObject'));
      expect(store, contains('Weekend Community Food Pantry'));
      expect(store, contains('Youth Code Camp Mentorship'));
    });

    test('UI covers summary card, opportunity list, local registration, and hours logging', () {
      final app = GoodHoursStarter.kotlinFiles['GoodHoursApp.kt']!;
      expect(app, contains('VolunteerSummaryCard'));
      expect(app, contains('OpportunityCard'));
      expect(app, contains('RecordCard'));
      expect(app, contains('LogHoursSheet'));
      expect(app, contains('Register Locally'));
    });

    test('uses no external database dependencies', () {
      for (final entry in GoodHoursStarter.kotlinFiles.entries) {
        expect(entry.value.contains('room'), isFalse);
        expect(entry.value.contains('sqldelight'), isFalse);
      }
    });
  });

  group('AndroidTemplateGenerator — GoodHours Integration', () {
    final files = AndroidTemplateGenerator.generate(
      template: AndroidStarterTemplate.goodHours,
      projectName: 'My Volunteer App',
    );

    test('places all GoodHours Kotlin sources under com.nomad.goodhours', () {
      expect(files.containsKey('app/src/main/java/com/nomad/goodhours/MainActivity.kt'), isTrue);
      expect(files.containsKey('app/src/main/java/com/nomad/goodhours/VolunteerModels.kt'), isTrue);
      expect(files.containsKey('app/src/main/java/com/nomad/goodhours/VolunteerStore.kt'), isTrue);
      expect(files.containsKey('app/src/main/java/com/nomad/goodhours/GoodHoursApp.kt'), isTrue);
    });

    test('gradle and manifest are customized for goodhours', () {
      final gradle = files['app/build.gradle.kts']!;
      expect(gradle, contains('namespace = "com.nomad.goodhours"'));
      expect(gradle, contains('applicationId = "com.nomad.goodhours"'));
      expect(files['app/src/main/AndroidManifest.xml'], contains('android:label="My Volunteer App"'));
      expect(files['settings.gradle.kts'], contains('MyVolunteerApp'));
    });

    test('goodhours is isolated from other templates', () {
      for (final entry in files.entries) {
        expect(entry.value.contains('com.nomad.memo'), isFalse);
        expect(entry.value.contains('com.nomad.penny'), isFalse);
        expect(entry.value.contains('com.nomad.progress'), isFalse);
      }
    });
  });
}
