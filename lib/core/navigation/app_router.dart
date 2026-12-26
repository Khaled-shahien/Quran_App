import 'package:sakina_app/features/hadeath/presentation/screens/hadith_library_screen.dart';
import 'package:sakina_app/features/khatma/presentation/screens/group_khatma_screen.dart';
import 'package:sakina_app/features/prayers/presentation/screens/month_timetable_screen.dart';
import 'package:sakina_app/features/search/unified_search_screen.dart';
import 'package:sakina_app/features/recitation/presentation/screens/recitation_listen_screen.dart';
import 'package:sakina_app/features/quran/presentation/screens/hifz_screens.dart';
import 'package:sakina_app/features/practice_log/presentation/practice_log_screen.dart';
import 'package:sakina_app/features/calendar/presentation/hijri_calendar_screen.dart';
import 'package:sakina_app/features/duas/presentation/screens/hisn_screens.dart';
import 'package:sakina_app/features/duas/data/hisn_almuslim.dart';
import 'package:sakina_app/features/quran/presentation/screens/saved_verses_screen.dart';
import 'package:sakina_app/features/settings/presentation/screens/alert_health_screen.dart';
import 'package:sakina_app/core/theme/app_spacing.dart';
import 'package:sakina_app/l10n/localization.dart';
import 'package:flutter/foundation.dart';
import 'main_navigation_shell.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/settings/presentation/screens/data_sources_screen.dart';
import '../../features/onboarding/presentation/widgets/current_wird_widget.dart';
import '../../features/quran/presentation/screens/quran_search_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../di/service_locator.dart';
import '../result/result.dart';
import '../router/fade_slide_route.dart';
import '../widgets/pulse_loader.dart';
import 'package:sakina_app/features/duas/domain/azkar_category.dart';
import '../../features/duas/presentation/screens/azkar_details_screen.dart';
import '../../features/duas/presentation/screens/azkar_screen.dart';
import '../../features/duas/presentation/screens/duas_screen.dart';
import '../../features/hadeath/domain/entities/hadeath_entity.dart';
import '../../features/hadeath/domain/repositories/hadeath_repository.dart';
import '../../features/hadeath/presentation/screens/'
    'hadeath_details_screen.dart';
import '../../features/hadeath/presentation/screens/hadeath_screen.dart';
import '../../features/islamic_guide/domain/repositories/islamic_guide_repository.dart';
import '../../features/islamic_guide/presentation/providers/islamic_guide_provider.dart';
import '../../features/islamic_guide/presentation/screens/islamic_guide_screen.dart';
import '../../features/sira/presentation/screens/battle_details_screen.dart';
import '../../features/sira/presentation/screens/battles_screen.dart';
import '../../features/sira/presentation/screens/companion_profile_screen.dart';
import '../../features/sira/presentation/screens/companions_screen.dart';
import '../../features/sira/presentation/screens/sira_hub_screen.dart';
import '../../features/sira/presentation/screens/sira_saved_screen.dart';
import '../../features/khatma/presentation/screens/khatma_duration_screen.dart';
import '../../features/khatma/presentation/screens/khatma_location_screen.dart';
import '../../features/media/presentation/providers/articles_provider.dart';

import '../../features/media/presentation/providers/video_provider.dart';
import '../../features/media/presentation/screens/articles_screen.dart';
import '../../features/duas/data/repositories/adhan_adhkar_repository.dart';
import '../../features/duas/presentation/screens/after_adhan_screen.dart';
import '../../features/recitation/presentation/screens/recitation_downloads_screen.dart';
import '../../features/recitation/presentation/screens/recitation_screen.dart';
import '../../features/media/presentation/screens/video_screen.dart';
import '../../features/onboarding/presentation/screens/home_screen.dart';
import '../../features/onboarding/presentation/screens/media_screen.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/onboarding/presentation/screens/permission_onboarding_screen.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';
import '../../features/qibla/presentation/screens/qibla_screen.dart';
import '../../features/prayers/presentation/screens/prayer_times_screen.dart';
import '../../features/quran/domain/entities/surah_entity.dart';
import '../../features/quran/domain/repositories/surah_repository.dart';
import '../../features/quran/presentation/screens/asma_al_husna_screen.dart';
import '../../features/quran/presentation/screens/quran_screen.dart';
import '../../features/quran/presentation/screens/surah_details_screen.dart';
import '../../features/quran/presentation/screens/tasbeeh_screen.dart';
import '../../features/settings/presentation/screens/'
    'notification_test_screen.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Page<void> _fadePage(GoRouterState state, Widget child) {
  return buildFadeSlidePage<void>(state: state, child: child);
}

Map<String, dynamic>? _routeExtra(Object? value) {
  if (value is! Map) return null;
  return <String, dynamic>{
    for (final entry in value.entries)
      if (entry.key is String) entry.key as String: entry.value,
  };
}

int? _routeInt(Map<String, dynamic>? extra, String key) {
  final value = extra?[key];
  if (value is num && value.isFinite) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

final GoRouter appRouter = GoRouter(
  navigatorKey: appNavigatorKey,
  initialLocation: '/splash',
  // A stale notification payload or link must not end on GoRouter's
  // default English error page.
  errorPageBuilder: (context, state) =>
      _fadePage(state, const RouteNotFoundScreen()),
  routes: <RouteBase>[
    ShellRoute(
      builder: (context, state, child) =>
          MainNavigationShell(location: state.uri.path, child: child),
      routes: [
        GoRoute(
          path: '/home',
          pageBuilder: (context, state) => _fadePage(state, const HomeScreen()),
        ),
        GoRoute(
          path: '/quran',
          pageBuilder: (context, state) =>
              _fadePage(state, const QuranScreen()),
        ),
        GoRoute(
          path: '/prayers',
          pageBuilder: (context, state) =>
              _fadePage(state, const PrayerTimesScreen()),
        ),
        GoRoute(
          path: '/duas',
          pageBuilder: (context, state) =>
              _fadePage(state, const AzkarScreen()),
        ),
        GoRoute(
          path: '/settings',
          pageBuilder: (context, state) =>
              _fadePage(state, const SettingsScreen()),
        ),
      ],
    ),
    GoRoute(
      path: '/settings/alert-health',
      pageBuilder: (context, state) =>
          _fadePage(state, const AlertHealthScreen()),
    ),
    GoRoute(
      path: '/settings/data-sources',
      pageBuilder: (context, state) =>
          _fadePage(state, const DataSourcesScreen()),
    ),
    GoRoute(
      path: '/quran/saved',
      pageBuilder: (context, state) =>
          _fadePage(state, const SavedVersesScreen()),
    ),
    GoRoute(
      path: '/duas/hisn',
      pageBuilder: (context, state) =>
          _fadePage(state, const HisnChaptersScreen()),
    ),
    GoRoute(
      path: '/duas/hisn/:id',
      pageBuilder: (context, state) {
        final int? id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return _fadePage(
            state,
            _RouteDataErrorScreen(message: l10nOf(context).hisnLoadFailed),
          );
        }
        final Object? source = state.extra;
        return _fadePage(
          state,
          HisnChapterScreen(
            chapterId: id,
            source: source is HisnAlMuslim ? source : null,
          ),
        );
      },
    ),
    GoRoute(
      path: '/search',
      pageBuilder: (context, state) =>
          _fadePage(state, const UnifiedSearchScreen()),
    ),
    GoRoute(
      path: '/recitation/listen',
      pageBuilder: (context, state) =>
          _fadePage(state, const RecitationListenScreen()),
    ),
    GoRoute(
      path: '/quran/hifz',
      pageBuilder: (context, state) => _fadePage(state, const HifzScreen()),
    ),
    GoRoute(
      path: '/hadeath/library',
      pageBuilder: (context, state) =>
          _fadePage(state, const HadithLibraryScreen()),
    ),
    GoRoute(
      path: '/khatma/group',
      pageBuilder: (context, state) =>
          _fadePage(state, const GroupKhatmaScreen()),
    ),
    GoRoute(
      path: '/prayers/month',
      pageBuilder: (context, state) =>
          _fadePage(state, const MonthTimetableScreen()),
    ),
    GoRoute(
      path: '/prayers/log',
      pageBuilder: (context, state) =>
          _fadePage(state, const PracticeLogScreen()),
    ),
    GoRoute(
      path: '/calendar',
      pageBuilder: (context, state) =>
          _fadePage(state, const HijriCalendarScreen()),
    ),
    GoRoute(
      path: '/quran/search',
      pageBuilder: (context, state) =>
          _fadePage(state, const QuranSearchScreen()),
    ),
    GoRoute(
      path: '/khatma',
      pageBuilder: (context, state) => _fadePage(
        state,
        Scaffold(
          appBar: AppBar(
            title: Text(l10nOf(context).appRouterMessage1),
            actions: [
              IconButton(
                tooltip: l10nOf(context).groupTitle,
                icon: const Icon(Icons.groups_outlined),
                onPressed: () => context.push('/khatma/group'),
              ),
            ],
          ),
          body: const SingleChildScrollView(child: CurrentWirdWidget()),
        ),
      ),
    ),
    GoRoute(
      path: '/splash',
      pageBuilder: (context, state) => _fadePage(state, const SplashScreen()),
    ),
    GoRoute(
      path: '/onboarding',
      pageBuilder: (context, state) =>
          _fadePage(state, const OnboardingScreen()),
    ),
    GoRoute(
      path: '/onboarding/permissions',
      pageBuilder: (context, state) =>
          _fadePage(state, const PermissionOnboardingScreen()),
    ),

    GoRoute(
      path: '/quran/surah/:number',
      pageBuilder: (context, state) {
        final int? surahNumber = int.tryParse(
          state.pathParameters['number'] ?? '',
        );
        final Map<String, dynamic>? extra = _routeExtra(state.extra);
        final SurahEntity? surah = extra?['surah'] is SurahEntity
            ? extra!['surah'] as SurahEntity
            : null;
        final int? initialSurahNumber = _routeInt(extra, 'initialSurahNumber');
        final int? initialAyahNumber = _routeInt(extra, 'initialAyahNumber');
        final int? initialPageNumber = _routeInt(extra, 'initialPageNumber');
        final String? rangeTrackingUnit =
            extra?['rangeTrackingUnit'] as String?;
        final int? rangeFromUnit = _routeInt(extra, 'rangeFromUnit');
        final int? rangeToUnit = _routeInt(extra, 'rangeToUnit');
        final bool openAtBookmark = extra?['openBookmark'] == true;

        if (surahNumber == null) {
          return _fadePage(
            state,
            _RouteDataErrorScreen(message: l10nOf(context).appRouterMessage2),
          );
        }

        if (surah == null) {
          return _fadePage(
            state,
            _SurahDetailsRouteLoader(
              surahNumber: surahNumber,
              initialSurahNumber: initialSurahNumber,
              initialAyahNumber: initialAyahNumber,
              initialPageNumber: initialPageNumber,
              rangeTrackingUnit: rangeTrackingUnit,
              rangeFromUnit: rangeFromUnit,
              rangeToUnit: rangeToUnit,
              openAtBookmark: openAtBookmark,
            ),
          );
        }

        return _fadePage(
          state,
          SurahDetailsScreen(
            surah: surah,
            surahNumber: surahNumber,
            initialSurahNumber: initialSurahNumber,
            initialAyahNumber: initialAyahNumber,
            initialPageNumber: initialPageNumber,
            rangeTrackingUnit: rangeTrackingUnit,
            rangeFromUnit: rangeFromUnit,
            rangeToUnit: rangeToUnit,
            openAtBookmark: openAtBookmark,
          ),
        );
      },
    ),

    GoRoute(
      path: '/qibla',
      pageBuilder: (context, state) => _fadePage(state, const QiblaScreen()),
    ),

    GoRoute(
      path: '/duas/all',
      pageBuilder: (context, state) => _fadePage(state, const DuasScreen()),
    ),
    GoRoute(
      path: '/azkar/details',
      pageBuilder: (context, state) {
        final Map<String, dynamic>? extra = _routeExtra(state.extra);
        return _fadePage(
          state,
          AzkarDetailsScreen(
            categoryName: extra?['categoryName'] as String? ?? '',
          ),
        );
      },
    ),
    GoRoute(
      path: '/duas/morning',
      pageBuilder: (context, state) => _fadePage(
        state,
        AzkarDetailsScreen(categoryName: AzkarCategory.morning.key),
      ),
    ),
    GoRoute(
      path: '/duas/evening',
      pageBuilder: (context, state) => _fadePage(
        state,
        AzkarDetailsScreen(categoryName: AzkarCategory.evening.key),
      ),
    ),
    GoRoute(
      path: '/hadeath',
      pageBuilder: (context, state) => _fadePage(state, const HadeathScreen()),
    ),
    GoRoute(
      path: '/hadeath/details/:index',
      pageBuilder: (context, state) {
        final HadeathEntity? hadeath = state.extra is HadeathEntity
            ? state.extra as HadeathEntity
            : null;
        final int? index = int.tryParse(state.pathParameters['index'] ?? '');

        if (index == null) {
          return _fadePage(
            state,
            _RouteDataErrorScreen(message: l10nOf(context).appRouterMessage3),
          );
        }

        if (hadeath == null) {
          return _fadePage(state, _HadeathDetailsRouteLoader(index: index));
        }

        return _fadePage(state, HadeathDetailsScreen(hadeath: hadeath));
      },
    ),
    GoRoute(
      path: '/guide',
      pageBuilder: (context, state) => _fadePage(
        state,
        ChangeNotifierProvider<IslamicGuideProvider>(
          create: (_) =>
              IslamicGuideProvider(repository: getIt<IslamicGuideRepository>())
                ..load(),
          child: IslamicGuideScreen(
            initialSectionId: state.uri.queryParameters['section'],
          ),
        ),
      ),
    ),
    // Battles and companions. Entered from the home tile only.
    GoRoute(
      path: '/sira',
      pageBuilder: (context, state) => _fadePage(state, const SiraHubScreen()),
    ),
    GoRoute(
      path: '/sira/battles',
      pageBuilder: (context, state) => _fadePage(state, const BattlesScreen()),
    ),
    GoRoute(
      path: '/sira/battles/:id',
      pageBuilder: (context, state) => _fadePage(
        state,
        BattleDetailsScreen(battleId: state.pathParameters['id'] ?? ''),
      ),
    ),
    GoRoute(
      path: '/sira/companions',
      pageBuilder: (context, state) =>
          _fadePage(state, const CompanionsScreen()),
    ),
    GoRoute(
      path: '/sira/companions/:id',
      pageBuilder: (context, state) => _fadePage(
        state,
        CompanionProfileScreen(companionId: state.pathParameters['id'] ?? ''),
      ),
    ),
    GoRoute(
      path: '/sira/saved',
      pageBuilder: (context, state) =>
          _fadePage(state, const SiraSavedScreen()),
    ),
    GoRoute(
      path: '/tasbeeh',
      pageBuilder: (context, state) => _fadePage(state, const TasbeehScreen()),
    ),
    GoRoute(
      path: '/asma',
      pageBuilder: (context, state) =>
          _fadePage(state, const AsmaAlHusnaScreen()),
    ),
    GoRoute(
      path: '/media',
      pageBuilder: (context, state) => _fadePage(state, const MediaScreen()),
    ),
    GoRoute(
      path: '/media/articles',
      pageBuilder: (context, state) => _fadePage(
        state,
        ChangeNotifierProvider<ArticlesProvider>(
          create: (_) => getIt<ArticlesProvider>()..loadArticles(),
          child: const ArticlesScreen(),
        ),
      ),
    ),
    // In-app Quran recitation (replaces the old external-link audio list).
    GoRoute(path: '/media/audio', redirect: (context, state) => '/recitation'),
    GoRoute(
      path: '/after-adhan',
      pageBuilder: (context, state) => _fadePage(
        state,
        AfterAdhanScreen(
          repository: getIt<AdhanAdhkarRepository>(),
          prayerName: state.uri.queryParameters['prayer'],
        ),
      ),
    ),
    GoRoute(
      path: '/recitation',
      pageBuilder: (context, state) =>
          _fadePage(state, const RecitationScreen()),
    ),
    GoRoute(
      path: '/recitation/downloads',
      pageBuilder: (context, state) =>
          _fadePage(state, const RecitationDownloadsScreen()),
    ),
    GoRoute(
      path: '/media/videos',
      pageBuilder: (context, state) => _fadePage(
        state,
        ChangeNotifierProvider<VideoProvider>(
          create: (_) => getIt<VideoProvider>()..loadVideos(),
          child: const VideoScreen(),
        ),
      ),
    ),
    if (kDebugMode)
      GoRoute(
        path: '/settings/notification-test',
        pageBuilder: (context, state) =>
            _fadePage(state, const NotificationTestScreen()),
      ),
    GoRoute(
      path: '/khatma/location',
      pageBuilder: (context, state) =>
          _fadePage(state, const KhatmaLocationScreen()),
    ),
    GoRoute(
      path: '/khatma/duration',
      pageBuilder: (context, state) {
        final Map<String, dynamic>? extra = _routeExtra(state.extra);
        final String startMode =
            extra?['startMode'] as String? ?? l10nOf(context).appRouterMessage4;
        final int? startJuz = _routeInt(extra, 'startJuz');

        return _fadePage(
          state,
          KhatmaDurationScreen(startMode: startMode, startJuz: startJuz),
        );
      },
    ),
  ],
);

class _RouteDataErrorScreen extends StatelessWidget {
  final String message;

  const _RouteDataErrorScreen({required this.message});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(l10nOf(context).appRouterMessage5)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

/// Shown for a location no route matches; offers the way back home.
class RouteNotFoundScreen extends StatelessWidget {
  const RouteNotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appRouterMessage5)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.routeNotFoundMessage, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: () => context.go('/home'),
                icon: const Icon(Icons.home_rounded),
                label: Text(l10n.routeBackHome),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SurahDetailsRouteLoader extends StatelessWidget {
  final int surahNumber;
  final int? initialSurahNumber;
  final int? initialAyahNumber;
  final int? initialPageNumber;
  final String? rangeTrackingUnit;
  final int? rangeFromUnit;
  final int? rangeToUnit;
  final bool openAtBookmark;

  const _SurahDetailsRouteLoader({
    required this.surahNumber,
    this.initialSurahNumber,
    this.initialAyahNumber,
    this.initialPageNumber,
    this.rangeTrackingUnit,
    this.rangeFromUnit,
    this.rangeToUnit,
    this.openAtBookmark = false,
  });

  @override
  Widget build(BuildContext context) => _OnceFutureBuilder<Result<SurahEntity>>(
    load: () => context.read<SurahRepository>().getSurahByIndex(surahNumber),
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: PulseLoader(lines: 5)));
      }

      final SurahEntity? surah = snapshot.data?.valueOrNull;
      if (snapshot.hasError || surah == null) {
        return _RouteDataErrorScreen(
          message: l10nOf(context).appRouterMessage6,
        );
      }

      return SurahDetailsScreen(
        surah: surah,
        surahNumber: surahNumber,
        initialSurahNumber: initialSurahNumber,
        initialAyahNumber: initialAyahNumber,
        initialPageNumber: initialPageNumber,
        rangeTrackingUnit: rangeTrackingUnit,
        rangeFromUnit: rangeFromUnit,
        rangeToUnit: rangeToUnit,
        openAtBookmark: openAtBookmark,
      );
    },
  );
}

/// Starts [load] once per route instead of on every rebuild.
class _OnceFutureBuilder<T> extends StatefulWidget {
  const _OnceFutureBuilder({required this.load, required this.builder});

  final Future<T> Function() load;
  final AsyncWidgetBuilder<T> builder;

  @override
  State<_OnceFutureBuilder<T>> createState() => _OnceFutureBuilderState<T>();
}

class _OnceFutureBuilderState<T> extends State<_OnceFutureBuilder<T>> {
  late final Future<T> _future = widget.load();

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<T>(future: _future, builder: widget.builder);
}

class _HadeathDetailsRouteLoader extends StatefulWidget {
  final int index;

  const _HadeathDetailsRouteLoader({required this.index});

  @override
  State<_HadeathDetailsRouteLoader> createState() =>
      _HadeathDetailsRouteLoaderState();
}

class _HadeathDetailsRouteLoaderState
    extends State<_HadeathDetailsRouteLoader> {
  // Created once; a future built inside build() would reload on every rebuild.
  late final Future<Result<List<HadeathEntity>>> _ahadeth = context
      .read<HadeathRepository>()
      .getAllAhadeth();

  @override
  Widget build(BuildContext context) {
    final int index = widget.index;
    return FutureBuilder<Result<List<HadeathEntity>>>(
      future: _ahadeth,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: PulseLoader(lines: 5)));
        }

        final List<HadeathEntity> all =
            snapshot.data?.valueOrNull ?? const <HadeathEntity>[];
        if (snapshot.hasError || index < 0 || index >= all.length) {
          return _RouteDataErrorScreen(
            message: l10nOf(context).appRouterMessage7,
          );
        }

        return HadeathDetailsScreen(hadeath: all[index]);
      },
    );
  }
}
