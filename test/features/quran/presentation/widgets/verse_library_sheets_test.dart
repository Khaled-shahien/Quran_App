import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/core/database/app_database.dart';
import 'package:sakina_app/features/quran/data/repositories/verse_library_repository.dart';
import 'package:sakina_app/features/quran/presentation/providers/verse_library_controller.dart';
import 'package:sakina_app/features/quran/presentation/widgets/verse_library_sheets.dart';
import 'package:sakina_app/l10n/app_localizations_ar.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late AppDatabase database;
  late VerseLibraryController library;
  final l10n = AppLocalizationsAr();

  setUp(() async {
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    library = VerseLibraryController(
      VerseLibraryRepository(() async => database),
    );
    await library.ensureLoaded();
  });
  tearDown(() async {
    library.dispose();
    await database.close();
  });

  /// Opens a sheet from a row, then takes that row away, as the keyboard does
  /// when it makes the list behind shorter.
  Future<void> openFromLostRow(
    WidgetTester tester,
    Future<void> Function(BuildContext row) open,
  ) async {
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: shown,
            builder: (_, bool there, _) => there
                ? Builder(
                    builder: (row) => TextButton(
                      onPressed: () => open(row),
                      child: const Text('open'),
                    ),
                  )
                : const SizedBox(),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    shown.value = false;
    await tester.pumpAndSettle();
    expect(find.text('open'), findsNothing);
  }

  Future<void> tapAndStore(WidgetTester tester, String label) async {
    await tester.runAsync(() async {
      await tester.tap(find.text(label));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
  }

  testWidgets('a note that cannot be read is not opened as an empty one', (
    tester,
  ) async {
    final broken = VerseLibraryController(
      VerseLibraryRepository(() async => throw StateError('locked')),
    );
    addTearDown(broken.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () => showVerseNoteEditor(
                    context,
                    library: broken,
                    surah: 18,
                    ayah: 10,
                    title: 'title',
                  ),
                  child: const Text('note'),
                ),
                TextButton(
                  onPressed: () => showSaveVerseSheet(
                    context,
                    library: broken,
                    surah: 18,
                    ayah: 10,
                    title: 'title',
                  ),
                  child: const Text('save'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    for (final opener in ['note', 'save']) {
      await tester.tap(find.text(opener));
      await tester.pumpAndSettle();
      // An empty field here would replace what is stored when saved.
      expect(find.byType(TextField), findsNothing, reason: opener);
      expect(find.text(l10n.savedVerseFailed), findsOneWidget, reason: opener);
    }
  });

  testWidgets('a note is kept although its row went away', (tester) async {
    await openFromLostRow(
      tester,
      (row) => showVerseNoteEditor(
        row,
        library: library,
        surah: 18,
        ayah: 10,
        title: 'title',
      ),
    );
    await tester.enterText(find.byType(TextField), 'my note');
    await tapAndStore(tester, l10n.verseNoteSave);
    expect(library.noteAt(18, 10)?.body, 'my note');
    expect(find.text(l10n.verseNoteSaved), findsOneWidget);
  });

  testWidgets('a label is kept although its row went away', (tester) async {
    await openFromLostRow(
      tester,
      (row) => showSaveVerseSheet(
        row,
        library: library,
        surah: 2,
        ayah: 255,
        title: 'title',
      ),
    );
    await tester.enterText(find.byType(TextField), 'my label');
    await tapAndStore(tester, l10n.savedVerseSave);
    expect(library.savedAt(2, 255)?.label, 'my label');
    expect(find.text(l10n.savedVerseSaved), findsOneWidget);
  });
}
