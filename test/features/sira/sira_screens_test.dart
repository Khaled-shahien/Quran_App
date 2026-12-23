import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/core/theme/app_design.dart';
import 'package:sakina_app/core/theme/app_theme.dart';
import 'package:sakina_app/features/sira/domain/entities/sira_entities.dart';
import 'package:sakina_app/features/sira/presentation/providers/sira_favorites_controller.dart';
import 'package:sakina_app/features/sira/presentation/providers/sira_progress_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../accessibility/large_text_audit_test.dart' show scrollThrough;
import 'sira_test_helpers.dart';

void main() {
  late SharedPreferences prefs;
  late SiraCatalog catalog;

  setUpAll(() => catalog = realCatalog());
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
  });

  Future<void> open(
    WidgetTester tester,
    String location, {
    FakeSiraRepository? repository,
    ThemeData? theme,
    Locale locale = const Locale('ar'),
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      siraTestApp(
        prefs: prefs,
        location: location,
        repository: repository,
        theme: theme ?? AppTheme.lightTheme,
        locale: locale,
      ),
    );
    await tester.pumpAndSettle();
  }

  // The page's own vertical list, not a chip row or a text field.
  Finder scrollable() => find
      .byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      )
      .first;

  /// Scrolls the page until [finder] matches, then brings its first match
  /// into view. (`Finder.first` cannot be used while nothing matches.)
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    // Down to the end first, then back up.
    for (final double step in <double>[-300, 300]) {
      for (int i = 0; i < 120 && finder.evaluate().isEmpty; i++) {
        final ScrollPosition position = tester
            .state<ScrollableState>(scrollable())
            .position;
        final bool atEdge = step < 0
            ? position.pixels >= position.maxScrollExtent
            : position.pixels <= position.minScrollExtent;
        if (atEdge) break;
        await tester.drag(scrollable(), Offset(0, step));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }
    expect(finder, findsWidgets);
    await tester.ensureVisible(finder.first);
    await tester.pumpAndSettle();
  }

  group('hub', () {
    testWidgets('leads to the battles, the companions and the saved list', (
      tester,
    ) async {
      await open(tester, '/sira');
      expect(find.text('غزوات الرسول ﷺ'), findsOneWidget);
      expect(find.text('صحابة رسول الله ﷺ'), findsOneWidget);
      await reveal(tester, find.text('محفوظات السيرة'));
      expect(
        find.text('${catalog.battles.length} غزوات وسرايا مرتبة زمنيًا'),
        findsOneWidget,
      );

      await tester.tap(find.text('غزوات الرسول ﷺ'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sira-battles-search')), findsOneWidget);
    });

    testWidgets('offers a retry when the content cannot load', (tester) async {
      final FakeSiraRepository repository = FakeSiraRepository(fail: true);
      await open(tester, '/sira', repository: repository);
      expect(find.text('تعذر تحميل محتوى السيرة.'), findsOneWidget);

      repository.fail = false;
      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();
      expect(find.text('غزوات الرسول ﷺ'), findsOneWidget);
    });
  });

  group('battles list', () {
    testWidgets('searches by name and filters by year and kind', (
      tester,
    ) async {
      await open(tester, '/sira/battles');
      expect(find.byKey(const Key('sira-battle-badr')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('sira-battles-search')),
        'خيبر',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sira-battle-khaybar')), findsOneWidget);
      expect(find.byKey(const Key('sira-battle-badr')), findsNothing);

      await tester.tap(find.text('مسح التصفية'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'السرايا'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sira-battle-mutah')), findsOneWidget);
      expect(find.byKey(const Key('sira-battle-badr')), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'الغزوات'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, '2هـ'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sira-battle-badr')), findsOneWidget);
      expect(find.byKey(const Key('sira-battle-uhud')), findsNothing);
    });

    testWidgets('shows an empty state for no matches', (tester) async {
      await open(tester, '/sira/battles');
      await tester.enterText(
        find.byKey(const Key('sira-battles-search')),
        'زززززز',
      );
      await tester.pumpAndSettle();
      expect(
        find.text('لا توجد نتائج مطابقة. جرّب كلمات أخرى أو امسح التصفية.'),
        findsOneWidget,
      );
    });

    testWidgets('explains a ghazwa and a sariyya', (tester) async {
      await open(tester, '/sira/battles');
      await tester.tap(find.text('ما الفرق بين الغزوة والسرية؟'));
      await tester.pumpAndSettle();
      expect(find.text(catalog.battlesIntro.first.text), findsOneWidget);
    });
  });

  group('battle details', () {
    testWidgets('shows every part of the page and the verses with markers', (
      tester,
    ) async {
      await open(tester, '/sira/battles/badr');
      final Battle badr = catalog.battle('badr')!;
      expect(find.text(badr.summary), findsOneWidget);
      for (final String heading in <String>[
        'معلومات أساسية',
        'الخلفية والأسباب',
        'تسلسل الأحداث',
        'أبرز الشخصيات',
        'النتائج',
        'ما نزل فيها من القرآن',
        'أحاديث صحيحة',
        'دروس وعبر',
        'المصادر',
      ]) {
        await reveal(tester, find.text(heading));
        expect(find.text(heading), findsOneWidget, reason: heading);
      }
      await reveal(tester, find.textContaining('﴾'));
      expect(find.textContaining(badr.quran.first.verses.first), findsWidgets);
      await reveal(tester, find.text('الحديث مع شرحه'));
      expect(find.textContaining('الدرجة: صحيح'), findsWidgets);
    });

    testWidgets('the infographic shows the armies and the toll in numbers', (
      tester,
    ) async {
      await open(tester, '/sira/battles/badr');
      // The other names are a highlighted fact under the poster.
      await reveal(tester, find.text('هل تعلم؟'));
      expect(find.text('هل تعلم؟'), findsOneWidget);
      await reveal(tester, find.text('القوتان'));
      expect(find.text('جيش المسلمين'), findsWidgets);
      expect(find.text('جيش قريش'), findsOneWidget);
      expect(find.text('310'), findsOneWidget);
      expect(find.text('1000'), findsOneWidget);
      // Each number shows the words it was read from.
      expect(find.textContaining('في النص: «'), findsWidgets);
      await reveal(tester, find.text('شهداء المسلمين'));
      expect(find.text('14'), findsOneWidget);
      expect(find.text('ستة من المهاجرين وثمانية من الأنصار'), findsOneWidget);
      await reveal(tester, find.text('أسرى قريش'));
      expect(find.text('قتلى قريش'), findsOneWidget);
    });

    testWidgets('sections are numbered ribbons read as headings', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await open(tester, '/sira/battles/badr');
      await reveal(tester, find.text('معلومات أساسية'));
      expect(find.bySemanticsLabel('القسم 1: معلومات أساسية'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('saving persists and the saved list shows it', (tester) async {
      await open(tester, '/sira/battles/uhud');
      await tester.tap(find.byTooltip('حفظ'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('إزالة من المحفوظات'), findsOneWidget);
      expect(prefs.getString(SiraFavoritesController.key), contains('uhud'));

      await open(tester, '/sira/saved');
      expect(find.byKey(const Key('sira-battle-uhud')), findsOneWidget);
      await tester.tap(find.byTooltip('إزالة من المحفوظات'));
      await tester.pumpAndSettle();
      expect(
        find.text('لم تحفظ شيئًا بعد. اضغط زر الحفظ في صفحة أي غزوة أو صحابي.'),
        findsOneWidget,
      );
    });

    testWidgets('a figure opens the companion profile', (tester) async {
      await open(tester, '/sira/battles/badr');
      final Finder hamza = find.text(catalog.companion('hamza')!.name);
      await reveal(tester, hamza);
      await tester.tap(hamza.first);
      await tester.pumpAndSettle();
      expect(find.text(catalog.companion('hamza')!.summary), findsOneWidget);
    });

    testWidgets('reading to the end marks the battle read', (tester) async {
      await open(tester, '/sira/battles/tabuk');
      await tester.fling(scrollable(), const Offset(0, -20000), 5000);
      await tester.pumpAndSettle();
      await tester.fling(scrollable(), const Offset(0, -20000), 5000);
      await tester.pumpAndSettle();
      expect(prefs.getString(SiraProgressController.key), contains('tabuk'));
    });

    testWidgets('an unknown id shows a message, not a crash', (tester) async {
      await open(tester, '/sira/battles/nowhere');
      expect(find.text('لم يُعثر على هذه الصفحة.'), findsOneWidget);
    });
  });

  group('companions', () {
    testWidgets('shows featured companions and filters by category', (
      tester,
    ) async {
      await open(tester, '/sira/companions');
      expect(find.text('صحابة بارزون'), findsOneWidget);
      expect(find.byKey(const Key('sira-featured-abu_bakr')), findsOneWidget);

      final CategoryInfo mothers = catalog.categoryInfo(
        CompanionCategory.mothers,
      )!;
      final Finder chip = find.widgetWithText(ChoiceChip, mothers.title);
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.text(mothers.note), findsOneWidget);
      expect(find.text('صحابة بارزون'), findsNothing);
      await reveal(tester, find.byKey(const Key('sira-companion-aisha')));
      expect(find.byKey(const Key('sira-companion-umar')), findsNothing);
    });

    testWidgets('the life timeline moves to the section it names', (
      tester,
    ) async {
      await open(tester, '/sira/companions/umar');
      await reveal(tester, find.text('محطات من حياته'));
      expect(find.text('محطات من حياته'), findsOneWidget);
      final Companion umar = catalog.companion('umar')!;
      final Finder death = find.text(umar.death!.text);
      expect(death, findsNothing);
      final Finder station = find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.text('الوفاة'),
      );
      await tester.dragUntilVisible(
        station,
        find.byType(SingleChildScrollView).first,
        const Offset(300, 0),
      );
      await tester.tap(station);
      await tester.pumpAndSettle();
      expect(death, findsOneWidget);
    });

    testWidgets('searches by title', (tester) async {
      await open(tester, '/sira/companions');
      await tester.enterText(
        find.byKey(const Key('sira-companions-search')),
        'الفاروق',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sira-companion-umar')), findsOneWidget);
      expect(find.byKey(const Key('sira-companion-ali')), findsNothing);
    });

    testWidgets('the profile links to the battles the companion attended', (
      tester,
    ) async {
      await open(tester, '/sira/companions/ali');
      final Companion ali = catalog.companion('ali')!;
      expect(find.text(ali.honorific), findsOneWidget);
      await reveal(tester, find.text('الغزوات المرتبطة'));
      final Finder khaybar = find.byKey(const Key('sira-battle-khaybar'));
      await reveal(tester, khaybar);
      await tester.tap(khaybar);
      await tester.pumpAndSettle();
      expect(find.text(catalog.battle('khaybar')!.summary), findsOneWidget);
    });
  });

  testWidgets('interface labels follow English; the content stays Arabic', (
    tester,
  ) async {
    await open(tester, '/sira/battles/badr', locale: const Locale('en'));
    expect(find.text(catalog.battle('badr')!.summary), findsOneWidget);
    await reveal(tester, find.text('Key facts'));
    expect(find.text('Key facts'), findsOneWidget);
  });

  group('accessibility', () {
    final List<(String, ThemeData)> looks = <(String, ThemeData)>[
      ('light', AppTheme.lightTheme),
      for (final AppDesign design in AppDesign.values)
        if (!design.alwaysDark) (design.name, AppTheme.dark(design)),
    ];
    const List<String> pages = <String>[
      '/sira',
      '/sira/battles',
      '/sira/battles/badr',
      '/sira/companions',
      '/sira/companions/khadija',
      '/sira/saved',
    ];
    for (final (String name, ThemeData theme) in looks) {
      for (final String page in pages) {
        testWidgets('$page at 200% text, small phone, RTL ($name)', (
          tester,
        ) async {
          final SemanticsHandle semantics = tester.ensureSemantics();
          tester.view.physicalSize = const Size(360, 640);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.pumpWidget(
            siraTestApp(prefs: prefs, location: page, theme: theme),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            Directionality.of(tester.element(find.byType(Scaffold).first)),
            TextDirection.rtl,
          );
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await scrollThrough(tester);
          semantics.dispose();
        });
      }
    }
  });
}
