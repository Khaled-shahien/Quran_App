import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:sakina_app/features/khatma/data/repositories/khatma_repository.dart';
import 'package:sakina_app/features/khatma/domain/models/khatma_model.dart';
import 'package:sakina_app/features/khatma/presentation/providers/khatma_provider.dart';
import 'package:sakina_app/features/khatma/presentation/screens/khatma_duration_screen.dart';
import 'package:sakina_app/features/khatma/presentation/screens/khatma_location_screen.dart';
import 'package:sakina_app/l10n/app_localizations.dart';
import 'package:sakina_app/l10n/localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/khatma_provider_test.dart' show FakeKhatmaReminderService;

/// The khatma that is created is the one that was chosen.
void main() {
  late KhatmaProvider provider;
  setUp(() => AppLanguage.set('en'));
  tearDown(() => AppLanguage.set('ar'));

  Future<void> pump(WidgetTester tester, {required String at}) async {
    tester.view
      ..physicalSize = const Size(900, 1800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    provider = KhatmaProvider(
      repository: KhatmaRepositoryImpl(prefs: prefs),
      reminderService: FakeKhatmaReminderService(),
    );
    final router = GoRouter(
      initialLocation: at,
      routes: [
        GoRoute(path: '/', builder: (_, _) => const KhatmaLocationScreen()),
        GoRoute(
          path: '/khatma/duration',
          builder: (_, state) {
            final extra = state.extra as Map<String, Object?>? ?? const {};
            return KhatmaDurationScreen(
              startMode: extra['startMode'] as String? ?? 'juz',
              startJuz: extra['startJuz'] as int?,
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp.router(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String from, String to) async {
    await tester.tap(find.text(from).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(to).last);
    await tester.pumpAndSettle();
  }

  testWidgets('going back to the beginning forgets the juz chosen before', (
    tester,
  ) async {
    await pump(tester, at: '/');
    await choose(tester, 'Start of the mushaf', 'Chosen juz');
    await choose(tester, 'Juz 1', 'Juz 3');
    await choose(tester, 'Chosen juz', 'Start of the mushaf');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<KhatmaDurationScreen>(find.byType(KhatmaDurationScreen))
          .startJuz,
      1,
    );
  });

  testWidgets('a juz and a half a day is three hizbs, not two juz', (
    tester,
  ) async {
    await pump(tester, at: '/khatma/duration');
    await choose(tester, 'Page (604)', 'Juz (30)');
    await tester.tap(find.text('By daily amount'));
    await tester.pumpAndSettle();
    expect(find.text('1 juz'), findsOneWidget);
    await tester.tap(find.byTooltip('More each day'));
    await tester.pumpAndSettle();
    expect(find.text('1.5 juz'), findsOneWidget);
    expect(find.textContaining('3 hizbs a day, finishing on'), findsOneWidget);

    // The first ayah of the plan is read from the bundled text.
    await tester.runAsync(() async {
      await tester.tap(find.text('Continue'));
      while (provider.activeKhatma == null) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    final plan = provider.activeKhatma!;
    expect(plan.trackingUnit, KhatmaTrackingUnit.hizb);
    expect((plan.todayFromUnit, plan.todayToUnit), (1, 3));
  });

  testWidgets('a usual length is one tap away', (tester) async {
    await pump(tester, at: '/khatma/duration');
    expect(find.text('30 days'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, '60'));
    await tester.pumpAndSettle();
    expect(find.text('60 days'), findsOneWidget);
    expect(find.textContaining('11 pages a day, finishing on'), findsOneWidget);
  });
}
