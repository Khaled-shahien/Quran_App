import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakina_app/features/khatma/data/repositories/khatma_repository.dart';
import 'package:sakina_app/features/khatma/domain/models/khatma_model.dart';
import 'package:sakina_app/features/khatma/presentation/providers/khatma_provider.dart';
import 'package:sakina_app/features/quran/domain/entities/surah_entity.dart';
import 'package:sakina_app/features/quran/presentation/providers/bookmark_provider.dart';
import 'package:sakina_app/features/quran/presentation/screens/surah_details_screen.dart';
import 'package:sakina_app/features/settings/presentation/widgets/reading_preferences.dart';
import 'package:sakina_app/l10n/localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../khatma/presentation/providers/khatma_provider_test.dart'
    show FakeKhatmaReminderService;

/// Reading a wird that runs over several surahs, and opening the reader at a
/// page of the mushaf.
void main() {
  late SharedPreferences prefs;
  late BookmarkProvider bookmark;
  late KhatmaProvider khatma;

  final fatihah = SurahEntity(
    number: 1,
    name: 'سورة الفاتحة',
    englishName: '',
    englishNameTranslation: '',
    revelationType: 'Meccan',
    totalAyah: 7,
  );

  setUp(() async {
    rootBundle.evict('assets/quran_master.json');
    SharedPreferences.setMockInitialValues({
      ReadingPreferences.layoutKey: 'pages',
    });
    prefs = await SharedPreferences.getInstance();
    bookmark = BookmarkProvider(prefs: prefs);
    khatma = KhatmaProvider(
      repository: KhatmaRepositoryImpl(prefs: prefs),
      reminderService: FakeKhatmaReminderService(),
    );
  });

  Future<double> pump(WidgetTester tester, Widget reader) async {
    final pages = find.byKey(const Key('reader-pages'));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SharedPreferences>.value(value: prefs),
          ChangeNotifierProvider.value(value: bookmark),
          ChangeNotifierProvider<KhatmaProvider?>.value(value: khatma),
          ChangeNotifierProvider.value(value: khatma),
        ],
        child: MaterialApp(home: reader),
      ),
    );
    for (var i = 0; i < 50 && pages.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    return tester.widget<PageView>(pages).controller!.page!;
  }

  KhatmaModel plan() => KhatmaModel(
    id: 'k',
    startMode: '',
    startJuz: 1,
    startUnit: 1,
    startDate: DateTime.now(),
    trackingUnit: KhatmaTrackingUnit.page,
    goalType: KhatmaGoalType.byDailyAmount,
    plannedDurationDays: 30,
    dailyTargetUnits: 4,
    completedUnits: 0,
    reminderHour: 8,
    reminderMinute: 0,
  );

  testWidgets('saving the place in a wird leaves the bookmark alone', (
    tester,
  ) async {
    await tester.runAsync(() => khatma.startNewKhatma(plan()));
    await bookmark.saveBookmark(
      surahNumber: 18,
      surahName: 'سورة الكهف',
      pageIndex: 2,
      ayahNumber: 30,
    );
    await pump(
      tester,
      SurahDetailsScreen(
        surah: fatihah,
        surahNumber: 1,
        initialSurahNumber: 2,
        initialAyahNumber: 6,
        rangeTrackingUnit: 'page',
        rangeFromUnit: 1,
        rangeToUnit: 4,
      ),
    );
    await tester.tap(find.byTooltip(appL10n.readerButtonsMessage1).first);
    await tester.pumpAndSettle();

    expect((bookmark.surahNumber, bookmark.ayahNumber), (18, 30));
    final place = khatma.savedWirdPosition!;
    expect((place.surahNumber, place.ayahNumber), (2, 6));
    expect(find.text('تم حفظ موضع الورد الحالي'), findsOneWidget);
  });

  testWidgets('a wird already read bookmarks the verse in view', (
    tester,
  ) async {
    // Past wirds open the same way; their place is not the current one's.
    await pump(
      tester,
      SurahDetailsScreen(
        surah: fatihah,
        surahNumber: 1,
        initialSurahNumber: 2,
        initialAyahNumber: 6,
        rangeTrackingUnit: 'page',
        rangeFromUnit: 1,
        rangeToUnit: 4,
      ),
    );
    await tester.tap(find.byTooltip(appL10n.readerButtonsMessage1).first);
    await tester.pumpAndSettle();
    expect((bookmark.surahNumber, bookmark.ayahNumber), (2, 6));
    expect(bookmark.surahName, contains('البقرة'));
  });

  testWidgets('a mushaf page opens that page, not that many pages on', (
    tester,
  ) async {
    final page = await pump(
      tester,
      SurahDetailsScreen(
        surah: SurahEntity(
          number: 18,
          name: 'سورة الكهف',
          englishName: '',
          englishNameTranslation: '',
          revelationType: 'Meccan',
          totalAyah: 110,
        ),
        surahNumber: 18,
        initialSurahNumber: 18,
        initialPageNumber: 295,
      ),
    );
    // Al-Kahf starts on page 293.
    expect(page, 2);
  });
}
