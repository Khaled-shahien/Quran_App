import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:sakina_app/core/result/result.dart';
import 'package:sakina_app/features/sira/data/sira_catalog_parser.dart';
import 'package:sakina_app/features/sira/domain/entities/sira_entities.dart';
import 'package:sakina_app/features/sira/domain/repositories/sira_repository.dart';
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
import 'package:shared_preferences/shared_preferences.dart';

const String siraAssetPath = 'assets/sira/sira_catalog.json';

SiraCatalog? _cached;

/// The bundled catalog, parsed once per test file.
SiraCatalog realCatalog() =>
    _cached ??= parseSiraCatalog(File(siraAssetPath).readAsStringSync());

/// Serves the bundled catalog, or fails while [fail] is set.
class FakeSiraRepository implements SiraRepository {
  FakeSiraRepository({this.fail = false});

  bool fail;
  int calls = 0;

  @override
  Future<Result<SiraCatalog>> getCatalog() => Result.guard(() async {
    calls++;
    if (fail) throw StateError('unreadable');
    return realCatalog();
  }, onError: (error, _) => ContentFailure(cause: error));
}

/// The section's routes, as the app declares them.
GoRouter siraRouter(String initialLocation) => GoRouter(
  initialLocation: initialLocation,
  routes: <RouteBase>[
    GoRoute(path: '/sira', builder: (_, _) => const SiraHubScreen()),
    GoRoute(path: '/sira/battles', builder: (_, _) => const BattlesScreen()),
    GoRoute(
      path: '/sira/battles/:id',
      builder: (_, state) =>
          BattleDetailsScreen(battleId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/sira/companions',
      builder: (_, _) => const CompanionsScreen(),
    ),
    GoRoute(
      path: '/sira/companions/:id',
      builder: (_, state) =>
          CompanionProfileScreen(companionId: state.pathParameters['id']!),
    ),
    GoRoute(path: '/sira/saved', builder: (_, _) => const SiraSavedScreen()),
  ],
);

/// The section in an Arabic app with its three app-wide controllers.
Widget siraTestApp({
  required SharedPreferences prefs,
  String location = '/sira',
  SiraRepository? repository,
  ThemeData? theme,
  Locale locale = const Locale('ar'),
}) => MultiProvider(
  providers: [
    ChangeNotifierProvider<SiraController>(
      create: (_) =>
          SiraController(repository: repository ?? FakeSiraRepository()),
    ),
    ChangeNotifierProvider<SiraFavoritesController>(
      create: (_) => SiraFavoritesController(prefs),
    ),
    ChangeNotifierProvider<SiraProgressController>(
      create: (_) => SiraProgressController(prefs),
    ),
  ],
  child: MaterialApp.router(
    theme: theme,
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    routerConfig: siraRouter(location),
  ),
);
