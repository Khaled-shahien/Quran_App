import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:sakina_app/features/quran/domain/entities/surah_entity.dart';
import 'package:sakina_app/features/quran/domain/services/reader_layout.dart';
import 'package:sakina_app/features/quran/presentation/providers/bookmark_provider.dart';
import 'package:sakina_app/features/quran/presentation/screens/surah_details_screen.dart';
import 'package:sakina_app/features/settings/presentation/widgets/reading_preferences.dart';
import 'package:sakina_app/l10n/localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The way from the end of a surah to the next one.
void main() {
  final nextButton = find.byKey(const Key('reader-next-surah'));

  Future<GoRouter> open(
    WidgetTester tester,
    int surah, {
    required ReaderLayout layout,
    int? rangeFromUnit,
  }) async {
    SharedPreferences.setMockInitialValues({
      ReadingPreferences.layoutKey: layout.name,
      // The next surah was read before; it still opens at its start.
      ReadingPreferences.lastAyahKey(113): 4,
    });
    final prefs = await SharedPreferences.getInstance();
    final bookmark = BookmarkProvider(prefs: prefs);
    addTearDown(bookmark.dispose);
    final router = GoRouter(
      initialLocation: '/quran/surah/$surah',
      routes: [
        GoRoute(
          path: '/quran/surah/:number',
          builder: (context, state) {
            final number = int.parse(state.pathParameters['number']!);
            final extra = state.extra as Map<String, dynamic>?;
            return SurahDetailsScreen(
              surah: SurahEntity(
                number: number,
                name: 'surah $number',
                englishName: '',
                englishNameTranslation: '',
                revelationType: 'Meccan',
                totalAyah: 5,
              ),
              surahNumber: number,
              initialAyahNumber: extra?['initialAyahNumber'] as int?,
              rangeFromUnit: rangeFromUnit,
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<SharedPreferences>.value(value: prefs),
            ChangeNotifierProvider.value(value: bookmark),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await rootBundle.loadString('assets/quran_master.json');
    });
    await tester.pumpAndSettle();
    return router;
  }

  for (final layout in ReaderLayout.values) {
    testWidgets('${layout.name}: the end of a surah opens the next', (
      tester,
    ) async {
      final router = await open(tester, 112, layout: layout);
      expect(nextButton, findsOneWidget);
      if (layout != ReaderLayout.pages) {
        expect(find.text(appL10n.readerNextSurah('الفلق')), findsOneWidget);
        await tester.ensureVisible(nextButton);
        await tester.pumpAndSettle();
      }
      await tester.tap(nextButton);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text('surah 113'), findsWidgets);
      expect(find.text('surah 112'), findsNothing);
      expect(
        router.canPop(),
        isFalse,
        reason: 'it takes the place of the last',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('nothing follows the last surah or a wird', (tester) async {
    await open(tester, 114, layout: ReaderLayout.continuous);
    expect(nextButton, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());

    await open(
      tester,
      112,
      layout: ReaderLayout.continuous,
      rangeFromUnit: 604,
    );
    expect(nextButton, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
