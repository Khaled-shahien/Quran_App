import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sakina_app/core/theme/app_theme.dart';
import 'package:sakina_app/features/sira/data/sira_repository_impl.dart';
import 'package:sakina_app/features/sira/presentation/providers/sira_controller.dart';
import 'package:sakina_app/features/sira/presentation/providers/sira_favorites_controller.dart';
import 'package:sakina_app/features/sira/presentation/providers/sira_progress_controller.dart';
import 'package:sakina_app/features/sira/presentation/screens/battle_details_screen.dart';
import 'package:sakina_app/features/sira/presentation/screens/battles_screen.dart';
import 'package:sakina_app/features/sira/presentation/screens/companion_profile_screen.dart';
import 'package:sakina_app/features/sira/presentation/screens/companions_screen.dart';
import 'package:sakina_app/features/sira/presentation/screens/sira_hub_screen.dart';
import 'package:sakina_app/features/sira/presentation/screens/sira_saved_screen.dart';
import 'package:sakina_app/l10n/app_localizations.dart';

/// On a device: the bundled catalog is read from the app's assets and
/// parsed in a background isolate, then the reader goes from the hub to a
/// battle, saves it, finds it in the saved list, and moves from a
/// companion's profile to a battle.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // The catalog is parsed in a background isolate, which pumpAndSettle does
  // not wait for; on a slow emulator the first frames still show the loader.
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (int i = 0; i < 300 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(finder, findsWidgets);
  }

  // Small screens put targets below (or, after scrolling, above) the fold,
  // where lazy lists have not built them yet: look down, then up.
  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    final Finder list = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .first;
    for (final double dy in const <double>[-300, 300]) {
      for (int i = 0; i < 60 && finder.evaluate().isEmpty; i++) {
        await tester.drag(list, Offset(0, dy));
        await tester.pump(const Duration(milliseconds: 80));
      }
    }
    await tester.ensureVisible(finder.first);
    await tester.pumpAndSettle();
  }

  Future<void> tapAfterScroll(WidgetTester tester, Finder finder) async {
    await scrollTo(tester, finder);
    await tester.tap(finder.first);
    await tester.pumpAndSettle();
  }

  // The section's headers have their own back button, labelled «الرجوع».
  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byTooltip('الرجوع').last);
    await tester.pumpAndSettle();
  }

  testWidgets('Sira flow: hub, battle, save, saved list, companion', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SiraController>(
            create: (_) => SiraController(repository: SiraRepositoryImpl()),
          ),
          ChangeNotifierProvider<SiraFavoritesController>(
            create: (_) => SiraFavoritesController(prefs),
          ),
          ChangeNotifierProvider<SiraProgressController>(
            create: (_) => SiraProgressController(prefs),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: GoRouter(
            initialLocation: '/sira',
            routes: <RouteBase>[
              GoRoute(path: '/sira', builder: (_, _) => const SiraHubScreen()),
              GoRoute(
                path: '/sira/battles',
                builder: (_, _) => const BattlesScreen(),
              ),
              GoRoute(
                path: '/sira/battles/:id',
                builder: (_, s) =>
                    BattleDetailsScreen(battleId: s.pathParameters['id']!),
              ),
              GoRoute(
                path: '/sira/companions',
                builder: (_, _) => const CompanionsScreen(),
              ),
              GoRoute(
                path: '/sira/companions/:id',
                builder: (_, s) => CompanionProfileScreen(
                  companionId: s.pathParameters['id']!,
                ),
              ),
              GoRoute(
                path: '/sira/saved',
                builder: (_, _) => const SiraSavedScreen(),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    // Hub -> battles -> Badr.
    await waitFor(tester, find.text('غزوات الرسول ﷺ', skipOffstage: false));
    await tapAfterScroll(tester, find.text('غزوات الرسول ﷺ'));
    await tapAfterScroll(tester, find.byKey(const Key('sira-battle-badr')));
    await scrollTo(tester, find.text('معلومات أساسية'));
    expect(find.text('معلومات أساسية'), findsOneWidget);

    // Save it, then find it in the saved list.
    await tester.tap(find.byTooltip('حفظ'));
    await tester.pumpAndSettle();
    await back(tester);
    await back(tester);
    await tapAfterScroll(tester, find.text('محفوظات السيرة'));
    expect(find.byKey(const Key('sira-battle-badr')), findsOneWidget);
    await back(tester);

    // Companions -> search -> profile -> one of their battles.
    await tapAfterScroll(tester, find.text('صحابة رسول الله ﷺ'));
    final Finder search = find.byKey(const Key('sira-companions-search'));
    await scrollTo(tester, search);
    await tester.enterText(search, 'الفاروق');
    await tester.pumpAndSettle();
    await tapAfterScroll(tester, find.byKey(const Key('sira-companion-umar')));
    await tapAfterScroll(tester, find.byKey(const Key('sira-battle-uhud')));
    // The battle page's first block; the profile has no such block.
    await scrollTo(tester, find.text('معلومات أساسية'));
    expect(find.text('معلومات أساسية'), findsOneWidget);
  });
}
