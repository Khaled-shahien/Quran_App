import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/core/widgets/sakina_hero_app_bar.dart';
import 'package:sakina_app/l10n/app_localizations.dart';

void main() {
  const Key action = Key('first-action');

  Future<void> open(
    WidgetTester tester, {
    required String language,
    required String title,
    int actions = 0,
  }) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SakinaHeroScaffold(
          title: title,
          actions: [
            for (int i = 0; i < actions; i++)
              IconButton(
                key: i == 0 ? action : null,
                icon: const Icon(Icons.star),
                onPressed: () {},
              ),
          ],
          slivers: const [SliverToBoxAdapter(child: SizedBox(height: 2000))],
        ),
      ),
    );
  }

  for (final (String language, String title) in const [
    ('ar', 'مواقيت الصلاة اليوم'),
    ('en', 'Prayer times today'),
  ]) {
    testWidgets('the closed title keeps clear of the buttons ($language)', (
      tester,
    ) async {
      await open(tester, language: language, title: title, actions: 4);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();

      final Rect text = tester.getRect(find.text(title));
      final Rect buttons = tester.getRect(find.byKey(action));
      expect(text.top, lessThan(56), reason: 'the header is closed');
      expect(text.overlaps(buttons), isFalse, reason: '$text $buttons');
      final Rect back = tester.getRect(find.byIcon(Icons.arrow_back_ios));
      expect(text.overlaps(back), isFalse, reason: '$text $back');
      expect(text.width, greaterThan(40));
    });
  }

  testWidgets('a long title has the width under the buttons when open', (
    tester,
  ) async {
    await open(tester, language: 'en', title: 'The beautiful names of God');
    final Rect text = tester.getRect(find.text('The beautiful names of God'));
    expect(text.width, greaterThan(300));
    expect(text.left, greaterThanOrEqualTo(24));
    expect(text.right, lessThanOrEqualTo(336));
  });
}
