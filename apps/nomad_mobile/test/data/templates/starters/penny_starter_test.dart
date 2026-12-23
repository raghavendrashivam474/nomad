import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_mobile/data/templates/android_starter_template.dart';
import 'package:nomad_mobile/data/templates/android_template_generator.dart';
import 'package:nomad_mobile/data/templates/starters/penny_starter.dart';

void main() {
  group('PennyStarter', () {
    test('provides all 4 Kotlin source files', () {
      expect(PennyStarter.kotlinFiles.keys, containsAll(<String>[
        'MainActivity.kt',
        'Transaction.kt',
        'TransactionStore.kt',
        'PennyApp.kt',
      ]));
      expect(PennyStarter.kotlinFiles.length, equals(4));
    });

    test('every Kotlin file is non-empty and declares the penny package', () {
      for (final entry in PennyStarter.kotlinFiles.entries) {
        expect(entry.value.trim().isNotEmpty, isTrue,
            reason: '${entry.key} is empty');
        expect(entry.value.startsWith('package com.nomad.penny'), isTrue,
            reason: '${entry.key} does not declare the penny package');
      }
    });

    test('TransactionStore persists via SharedPreferences and seeds sample data', () {
      final store = PennyStarter.kotlinFiles['TransactionStore.kt']!;
      expect(store, contains('getSharedPreferences'));
      expect(store, contains('JSONArray'));
      expect(store, contains('JSONObject'));
      expect(store, contains('Monthly Salary'));
      expect(store, contains('Apartment Rent'));
    });

    test('UI covers summary, breakdown, transaction list, and modal editor', () {
      final app = PennyStarter.kotlinFiles['PennyApp.kt']!;
      expect(app, contains('SummaryCard'));
      expect(app, contains('BreakdownView'));
      expect(app, contains('TransactionRow'));
      expect(app, contains('TransactionEditorSheet'));
      expect(app, contains('LinearProgressIndicator'));
      expect(app, contains('ModalBottomSheet'));
    });

    test('uses no external database dependencies', () {
      for (final entry in PennyStarter.kotlinFiles.entries) {
        expect(entry.value.contains('room'), isFalse);
        expect(entry.value.contains('sqldelight'), isFalse);
      }
    });
  });

  group('AndroidTemplateGenerator — Penny Integration', () {
    final files = AndroidTemplateGenerator.generate(
      template: AndroidStarterTemplate.penny,
      projectName: 'My Expense Tracker',
    );

    test('places all Penny Kotlin sources under com.nomad.penny', () {
      expect(files.containsKey('app/src/main/java/com/nomad/penny/MainActivity.kt'), isTrue);
      expect(files.containsKey('app/src/main/java/com/nomad/penny/Transaction.kt'), isTrue);
      expect(files.containsKey('app/src/main/java/com/nomad/penny/TransactionStore.kt'), isTrue);
      expect(files.containsKey('app/src/main/java/com/nomad/penny/PennyApp.kt'), isTrue);
    });

    test('gradle and manifest are customized for penny', () {
      final gradle = files['app/build.gradle.kts']!;
      expect(gradle, contains('namespace = "com.nomad.penny"'));
      expect(gradle, contains('applicationId = "com.nomad.penny"'));
      expect(files['app/src/main/AndroidManifest.xml'], contains('android:label="My Expense Tracker"'));
      expect(files['settings.gradle.kts'], contains('MyExpenseTracker'));
    });

    test('penny is isolated from other templates', () {
      for (final entry in files.entries) {
        expect(entry.value.contains('com.nomad.memo'), isFalse);
        expect(entry.value.contains('com.nomad.progress'), isFalse);
        expect(entry.value.contains('com.nomad.goodhours'), isFalse);
      }
    });
  });
}
