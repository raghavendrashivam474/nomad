import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_mobile/data/templates/starters/memo_starter.dart';

void main() {
  group('MemoStarter', () {
    test('provides the four Kotlin source files', () {
      expect(MemoStarter.kotlinFiles.keys, containsAll(<String>[
        'MainActivity.kt',
        'Note.kt',
        'NoteStore.kt',
        'MemoApp.kt',
      ]));
      expect(MemoStarter.kotlinFiles.length, equals(4));
    });

    test('every Kotlin file is non-empty and declares the memo package', () {
      for (final entry in MemoStarter.kotlinFiles.entries) {
        expect(entry.value.trim().isNotEmpty, isTrue,
            reason: '${entry.key} is empty');
        expect(entry.value.startsWith('package com.nomad.memo'), isTrue,
            reason: '${entry.key} does not declare the memo package');
      }
    });

    test('MainActivity is a valid Compose entry point', () {
      final main = MemoStarter.kotlinFiles['MainActivity.kt']!;
      expect(main, contains('class MainActivity : ComponentActivity()'));
      expect(main, contains('setContent'));
      expect(main, contains('MemoApp()'));
    });

    test('NoteStore persists via SharedPreferences and seeds once', () {
      final store = MemoStarter.kotlinFiles['NoteStore.kt']!;
      expect(store, contains('getSharedPreferences'));
      expect(store, contains('JSONArray'));
      expect(store, contains('JSONObject'));
      // Seeded exactly once on first launch, then saved — never re-created.
      expect(store, contains('val raw = prefs.getString(KEY_NOTES, null)'));
      expect(store, contains('saveNotes(seeded)'));
      expect(store, contains('Welcome to Memo'));
    });

    test('UI covers list, search, pin, categories, editor and delete', () {
      final app = MemoStarter.kotlinFiles['MemoApp.kt']!;
      expect(app, contains('NotesListScreen'));
      expect(app, contains('NoteEditorScreen'));
      expect(app, contains('Search notes'));
      expect(app, contains('FilterChip'));
      expect(app, contains('TopAppBar'));
      expect(app, contains('BackHandler'));
      expect(app, contains('AlertDialog'));
      expect(app, contains('mutableStateListOf'));
      expect(app, contains('EmptyState'));
    });

    test('uses no external dependencies beyond the Android framework', () {
      for (final entry in MemoStarter.kotlinFiles.entries) {
        expect(entry.value.contains('room'), isFalse,
            reason: '${entry.key} references Room');
        expect(entry.value.contains('retrofit'), isFalse,
            reason: '${entry.key} references Retrofit');
        expect(entry.value.contains('koin'), isFalse,
            reason: '${entry.key} references Koin');
      }
    });
  });
}
