import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakina_app/features/khatma/data/repositories/khatma_repository.dart';
import 'package:sakina_app/features/khatma/domain/models/khatma_model.dart';
import 'package:sakina_app/features/khatma/presentation/providers/khatma_provider.dart';
import 'package:sakina_app/features/onboarding/presentation/widgets/current_wird_widget.dart';
import 'package:sakina_app/l10n/app_localizations.dart';
import 'package:sakina_app/l10n/localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../khatma/presentation/providers/khatma_provider_test.dart'
    show FakeKhatmaReminderService;

KhatmaModel _plan({double completed = 0}) => KhatmaModel(
  id: 'k',
  startMode: 'بداية المصحف',
  startJuz: 1,
  startUnit: 1,
  startDate: DateTime.now(),
  trackingUnit: KhatmaTrackingUnit.juz,
  goalType: KhatmaGoalType.byDailyAmount,
  plannedDurationDays: 30,
  dailyTargetUnits: 1,
  completedUnits: completed,
  reminderHour: 20,
  reminderMinute: 0,
);

void main() {
  late KhatmaProvider provider;
  setUp(() => AppLanguage.set('en'));
  tearDown(() => AppLanguage.set('ar'));

  Future<void> pump(WidgetTester tester, KhatmaModel plan) async {
    tester.view
      ..physicalSize = const Size(400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    provider = KhatmaProvider(
      repository: KhatmaRepositoryImpl(prefs: prefs),
      reminderService: FakeKhatmaReminderService(),
    );
    await tester.runAsync(() => provider.startNewKhatma(plan));
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(child: CurrentWirdWidget()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Taps something that changes the plan and waits for the change: the next
  /// ayah is read from the bundled text.
  Future<void> tapAsync(WidgetTester tester, Finder finder) async {
    final before = provider.activeKhatma;
    await tester.tap(finder);
    for (var i = 0; i < 100 && identical(provider.activeKhatma, before); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets('finishing the wird can be undone from its message', (
    tester,
  ) async {
    await pump(tester, _plan());
    expect(find.text("Today's wird: from 1 to 1 (juz)"), findsOneWidget);
    // Nothing of the plan's stored Arabic words reaches the English screen.
    expect(find.text('Khatma started: Start of the mushaf'), findsOneWidget);
    await tapAsync(tester, find.text('I finished reading'));
    expect(find.text("Today's wird: from 2 to 2 (juz)"), findsOneWidget);
    await tapAsync(tester, find.text('Undo'));
    expect(find.text("Today's wird: from 1 to 1 (juz)"), findsOneWidget);
    expect(provider.activeKhatma!.completedUnits, 0);
  });

  testWidgets('a finished khatma makes way for the next one', (tester) async {
    await pump(tester, _plan(completed: 29));
    await tapAsync(tester, find.text('I finished reading'));
    expect(find.text('Khatma complete'), findsOneWidget);
    expect(find.text('Start a new khatma'), findsOneWidget);
    expect(find.text('Read the wird'), findsNothing);
    expect(find.text('I finished reading'), findsNothing);

    await tester.tap(find.text('Past khatmas (1)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('in 1 day'), findsWidgets);
  });

  testWidgets('the plan can be edited without starting again', (tester) async {
    await pump(tester, _plan(completed: 10));
    await tester.tap(find.byTooltip('Edit the plan'));
    await tester.pumpAndSettle();
    expect(find.text('1 juz'), findsOneWidget);
    await tester.tap(find.text('By duration'));
    await tester.pumpAndSettle();
    // The same pace in the other terms: 20 juz left, one a day.
    expect(find.text('20 days'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, '10'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 juz a day, finishing on'), findsOneWidget);
    await tapAsync(tester, find.text('Save the plan'));
    expect(find.text('Plan updated'), findsOneWidget);
    expect(find.text("Today's wird: from 11 to 12 (juz)"), findsOneWidget);
    expect(provider.activeKhatma!.completedUnits, 10);
  });

  testWidgets('no clipping at 200% text on a small phone', (tester) async {
    await pump(tester, _plan());
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // One above the other, so that no word is broken over two lines.
    final Rect read = tester.getRect(find.byType(FilledButton));
    final Rect finished = tester.getRect(find.byType(OutlinedButton));
    expect(finished.top, greaterThanOrEqualTo(read.bottom));
    expect(finished.width, read.width);
    await tester.ensureVisible(find.byTooltip('Edit the plan'));
    await tester.tap(find.byTooltip('Edit the plan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
