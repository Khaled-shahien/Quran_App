import 'package:sakina_app/core/services/backup_encryption.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/core/database/app_database.dart';
import 'package:sakina_app/core/services/user_data_backup.dart';
import 'package:sakina_app/features/quran/data/repositories/verse_library_repository.dart';
import 'package:sakina_app/l10n/app_localizations_ar.dart';
import 'package:sakina_app/features/settings/presentation/widgets/my_data_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Files implements BackupFiles {
  String? picked;
  String? savedName;
  Uint8List? savedBytes;

  @override
  Future<bool> save(String fileName, Uint8List bytes) async {
    savedName = fileName;
    savedBytes = bytes;
    return true;
  }

  @override
  Future<String?> pick() async => picked;
}

void main() {
  sqfliteFfiInit();
  late AppDatabase database;
  late SharedPreferences prefs;
  late UserDataBackup backup;
  late _Files files;
  late int restarts;

  setUp(() async {
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    SharedPreferences.setMockInitialValues({'theme_mode': 'dark'});
    prefs = await SharedPreferences.getInstance();
    backup = UserDataBackup(
      prefs: prefs,
      library: VerseLibraryRepository(() async => database),
    );
    files = _Files();
    restarts = 0;
  });
  tearDown(() => database.close());

  const Argon2Cost quick = (memoryKiB: 64, iterations: 1, parallelism: 1);

  Future<void> pump(WidgetTester tester, {Argon2Cost cost = quick}) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MyDataPreferences(
              files: files,
              backup: backup,
              restart: () async => restarts++,
              cipherCost: cost,
            ),
          ),
        ),
      );

  testWidgets('export saves a backup file', (tester) async {
    await pump(tester);
    await tester.tap(find.text('حفظ نسخة من بياناتي'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('passphrase-skip')));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(files.savedName, startsWith('sakina-backup-'));
    final decoded = jsonDecode(utf8.decode(files.savedBytes!)) as Map;
    expect((decoded['preferences'] as Map)['theme_mode'], 'dark');
  });

  Future<void> waitFor(WidgetTester tester, bool Function() done) =>
      tester.runAsync(() async {
        for (var i = 0; i < 100 && !done(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
        }
      });

  testWidgets('an encrypted export opens only with its passphrase', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('حفظ نسخة من بياناتي'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('passphrase')), 'short');
    await tester.enterText(find.byKey(const Key('passphrase-repeat')), 'short');
    await tester.tap(find.byKey(const Key('passphrase-ok')));
    await tester.pump();
    expect(find.text('ثمانية أحرف على الأقل'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('passphrase')),
      'correct horse',
    );
    await tester.enterText(
      find.byKey(const Key('passphrase-repeat')),
      'correct horse',
    );
    await tester.tap(find.byKey(const Key('passphrase-ok')));
    await waitFor(tester, () => files.savedBytes != null);
    await tester.pumpAndSettle();
    final saved = utf8.decode(files.savedBytes!);
    expect(saved, isNot(contains('theme_mode')));
    expect(BackupCipher.isEncrypted(saved), isTrue);

    // A wrong passphrase changes nothing.
    files.picked = saved;
    await prefs.setString('theme_mode', 'light');
    await tester.tap(find.text('استعادة بياناتي من ملف'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('passphrase')), 'wrong pass');
    await tester.tap(find.byKey(const Key('passphrase-ok')));

    const wrong = 'كلمة المرور غير صحيحة، أو أن الملف تغيّر.';
    await waitFor(tester, () => find.text(wrong).evaluate().isNotEmpty);
    expect(find.text(wrong), findsOneWidget);
    expect(prefs.getString('theme_mode'), 'light');

    await tester.tap(find.text('استعادة بياناتي من ملف'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('passphrase')),
      'correct horse',
    );
    await tester.tap(find.byKey(const Key('passphrase-ok')));
    await waitFor(
      tester,
      () => find.text('استعادة هذه النسخة؟').evaluate().isNotEmpty,
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('استعادة'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(prefs.getString('theme_mode'), 'dark');
  });

  testWidgets('the "one moment" dialog closes when settings has a navigator '
      'of its own', (tester) async {
    // As in the app: the settings tab sits inside the shell's navigator, and
    // dialogs open on the one above it.
    await tester.pumpWidget(
      MaterialApp(
        home: Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              body: MyDataPreferences(
                files: files,
                backup: backup,
                restart: () async => restarts++,
                cipherCost: (memoryKiB: 64, iterations: 1, parallelism: 1),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('حفظ نسخة من بياناتي'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('passphrase')),
      'correct horse',
    );
    await tester.enterText(
      find.byKey(const Key('passphrase-repeat')),
      'correct horse',
    );
    await tester.tap(find.byKey(const Key('passphrase-ok')));
    await waitFor(tester, () => files.savedBytes != null);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(MyDataPreferences), findsOneWidget);
  });

  testWidgets('the copy is saved although the keyboard pushed the section off '
      'the screen', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              // As in the settings page: long sections above this one.
              for (var i = 0; i < 6; i++) const SizedBox(height: 90),
              MyDataPreferences(
                files: files,
                backup: backup,
                restart: () async => restarts++,
                cipherCost: (memoryKiB: 64, iterations: 1, parallelism: 1),
              ),
              const SizedBox(height: 400),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('حفظ نسخة من بياناتي'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 400);
    await tester.pumpAndSettle();
    expect(find.byType(MyDataPreferences, skipOffstage: false), findsNothing);

    Future<void> submit(String first, String second) async {
      await tester.enterText(find.byKey(const Key('passphrase')), first);
      await tester.enterText(
        find.byKey(const Key('passphrase-repeat')),
        second,
      );
      await tester.tap(find.byKey(const Key('passphrase-ok')));
      await tester.pump();
    }

    // What is wrong can be read above the keyboard.
    await submit('correct horse', 'correct house');
    await tester.pumpAndSettle();
    final Rect dialog = tester.getRect(
      find.ancestor(
        of: find.byKey(const Key('passphrase')),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    final Rect error = tester.getRect(
      find.text(AppLocalizationsAr().myDataPassphraseMismatch),
    );
    expect(error.bottom, lessThanOrEqualTo(dialog.bottom));
    expect(error.top, greaterThanOrEqualTo(dialog.top));

    await submit('correct horse', 'correct horse');
    await waitFor(tester, () => files.savedBytes != null);
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(files.savedBytes, isNotNull);
    expect(find.text(AppLocalizationsAr().myDataExported), findsOneWidget);
  });

  testWidgets('going back while the copy is prepared does not leave the page', (
    tester,
  ) async {
    // Slow enough to go back before it ends.
    await pump(tester, cost: BackupCipher.defaultCost);
    await tester.tap(find.text('حفظ نسخة من بياناتي'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('passphrase')),
      'correct horse',
    );
    await tester.enterText(
      find.byKey(const Key('passphrase-repeat')),
      'correct horse',
    );
    await tester.tap(find.byKey(const Key('passphrase-ok')));
    final Finder busy = find.byType(CircularProgressIndicator);
    await waitFor(tester, () => busy.evaluate().isNotEmpty);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(busy, findsOneWidget);
    await waitFor(tester, () => files.savedBytes != null);
    await tester.pumpAndSettle();
    expect(busy, findsNothing);
    expect(find.byType(MyDataPreferences), findsOneWidget);
    expect(find.text(AppLocalizationsAr().myDataExported), findsOneWidget);
  });

  testWidgets('a page opened meanwhile stays, and the wait still ends', (
    tester,
  ) async {
    // Slow enough to open another page before the key is ready.
    await pump(tester, cost: BackupCipher.defaultCost);
    await tester.tap(find.text(AppLocalizationsAr().myDataExport));
    await tester.pumpAndSettle();
    for (final field in ['passphrase', 'passphrase-repeat']) {
      await tester.enterText(find.byKey(Key(field)), 'correct horse');
    }
    await tester.tap(find.byKey(const Key('passphrase-ok')));
    final Finder busy = find.text(AppLocalizationsAr().myDataWorking);
    await waitFor(tester, () => busy.evaluate().isNotEmpty);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    // As a tapped reminder does.
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const Text('surah')),
      ),
    );
    await tester.pump();
    await waitFor(tester, () => files.savedBytes != null);
    await tester.pumpAndSettle();
    expect(find.text('surah'), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(busy, findsNothing);
    expect(find.byType(MyDataPreferences), findsOneWidget);
  });

  testWidgets('a damaged encrypted file says so', (tester) async {
    final String whole = (await tester.runAsync(
      () => BackupCipher.encrypt(
        '{}',
        'correct horse',
        cost: (memoryKiB: 64, iterations: 1, parallelism: 1),
      ),
    ))!;
    final l10n = AppLocalizationsAr();
    final Finder said = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          {
            l10n.myDataFailed,
            l10n.myDataInvalidFile,
            l10n.myDataWrongPassphrase,
          }.contains(w.data),
    );
    // Cut short: not a wrong passphrase, and not a missing field either.
    final String short = base64Encode([1, 2, 3]);
    for (final String part in ['mac', 'nonce', 'salt', 'cost']) {
      final damaged = jsonDecode(whole) as Map<String, dynamic>;
      switch (part) {
        case 'mac':
          damaged['mac'] = short;
        case 'nonce':
          (damaged['cipher'] as Map)['nonce'] = short;
        case 'salt':
          (damaged['kdf'] as Map)['salt'] = short;
        case 'cost': // Within the app's limits, but the cipher refuses it.
          (damaged['kdf'] as Map)
            ..['memoryKiB'] = 8
            ..['parallelism'] = 8;
      }
      files.picked = jsonEncode(damaged);
      await tester.pumpWidget(const SizedBox());
      await pump(tester);
      await tester.tap(find.text('استعادة بياناتي من ملف'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('passphrase')),
        'correct horse',
      );
      await tester.tap(find.byKey(const Key('passphrase-ok')));
      await waitFor(tester, () => said.evaluate().isNotEmpty);
      expect(said, findsOneWidget, reason: part);
      if (part == 'cost') {
        expect(find.text(l10n.myDataFailed), findsOneWidget);
      }
      expect(restarts, 0);
    }
  });

  testWidgets('a foreign file is refused without changes', (tester) async {
    files.picked = '{"format":"other"}';
    await pump(tester);
    await tester.tap(find.text('استعادة بياناتي من ملف'));
    await tester.pumpAndSettle();
    expect(
      find.text('هذا الملف ليس نسخة من بيانات سكينة، أو أنه من إصدار أحدث.'),
      findsOneWidget,
    );
    expect(restarts, 0);
  });

  testWidgets('a backup is restored after confirmation', (tester) async {
    files.picked = jsonEncode({
      'format': 'sakina-backup',
      'version': 1,
      'preferences': {'theme_mode': 'light'},
      'database': {},
    });
    await pump(tester);
    await tester.tap(find.text('استعادة بياناتي من ملف'));
    await tester.pumpAndSettle();
    expect(find.text('استعادة هذه النسخة؟'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('استعادة'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(prefs.getString('theme_mode'), 'light');
    expect(restarts, 1);
  });

  testWidgets('erase asks first, then clears and restarts', (tester) async {
    await pump(tester);
    await tester.tap(find.text('مسح كل بياناتي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(prefs.getString('theme_mode'), 'dark');

    await tester.tap(find.text('مسح كل بياناتي'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('مسح البيانات'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(prefs.containsKey('theme_mode'), isFalse);
    expect(restarts, 1);
  });
}
