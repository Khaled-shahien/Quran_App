import 'package:flutter/services.dart';
import 'package:sakina_app/core/constants/app_links.dart';
import 'package:sakina_app/features/prayers/domain/prayer_time_adjustments.dart';
import 'package:sakina_app/features/prayers/domain/prayer_calculation_policy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sakina_app/core/providers/settings_provider.dart';
import 'package:sakina_app/core/result/result.dart';
import 'package:sakina_app/core/services/alarm_reschedule_task_service.dart';
import 'package:sakina_app/core/services/alarm_scheduler.dart';
import 'package:sakina_app/core/widgets/pressable.dart';
import 'package:sakina_app/core/theme/theme_provider.dart';
import 'package:sakina_app/features/hadeath/domain/repositories/hadeath_repository.dart';
import 'package:sakina_app/features/hadeath/presentation/providers/hadeath_provider.dart';
import 'package:sakina_app/features/duas/data/models/azkar_model.dart';
import 'package:sakina_app/features/duas/data/repositories/azkar_repository.dart';
import 'package:sakina_app/features/duas/data/repositories/duas_repository.dart';
import 'package:sakina_app/features/duas/presentation/providers/azkar_provider.dart';
import 'package:sakina_app/features/duas/presentation/providers/duas_provider.dart';
import 'package:sakina_app/features/hadeath/domain/entities/hadeath_entity.dart';
import 'package:sakina_app/features/khatma/data/repositories/khatma_repository.dart';
import 'package:sakina_app/features/khatma/presentation/providers/khatma_provider.dart';
import 'package:sakina_app/features/onboarding/presentation/providers/favorites_provider.dart';
import 'package:sakina_app/features/onboarding/presentation/screens/home_screen.dart';
import 'package:sakina_app/features/prayers/domain/entities/adhan_settings.dart';
import 'package:sakina_app/features/prayers/domain/entities/prayer_times_entity.dart';
import 'package:sakina_app/features/prayers/domain/repositories/prayer_times_repository.dart';

import 'package:sakina_app/features/prayers/presentation/providers/prayer_times_provider.dart';
import 'package:sakina_app/features/quran/domain/entities/surah_entity.dart';
import 'package:sakina_app/features/quran/domain/repositories/surah_repository.dart';
import 'package:sakina_app/features/quran/presentation/providers/bookmark_provider.dart';

class FakeAlarmScheduler implements AlarmScheduler {
  @override
  Future<Map<String, int>> getAlarmTime(String type) async => <String, int>{
    'hour': 7,
    'minute': 0,
  };

  @override
  Future<void> initialize({bool requestPermissions = false}) async {}

  @override
  Future<void> rescheduleSingleAlarm({
    required String type,
    required bool enabled,
    required int hour,
    required int minute,
  }) async {}

  @override
  Future<void> saveAlarmTime({
    required String type,
    required int hour,
    required int minute,
  }) async {}

  @override
  Future<void> updateAllAlarms({
    required bool isMorningEnabled,
    required bool isEveningEnabled,
    required bool isMulkEnabled,
    required bool isBaqarahEnabled,
    required bool isDailyVerseEnabled,
  }) async {}
}

class FakeRescheduleTaskService implements AlarmRescheduleTaskService {
  @override
  Future<void> registerImmediateRescheduleTask({
    String source = 'manual_settings_update',
  }) async {}
}

class FakePrayerTimesRepository implements PrayerTimesRepository {
  @override
  Future<Result<PrayerTimesEntity>> getPrayerTimes(
    DateTime date,
    double latitude,
    double longitude, {
    int calculationMethod = 3,
    AsrMadhab madhab = AsrMadhab.standard,
    String? timeZone,
    PrayerTimeAdjustments adjustments = PrayerTimeAdjustments.none,
  }) => Result.guard(
    () => _legacyGetPrayerTimes(
      date,
      latitude,
      longitude,
      calculationMethod: calculationMethod,
    ),
    onError: (error, _) => UnexpectedFailure(cause: error),
  );

  Future<PrayerTimesEntity> _legacyGetPrayerTimes(
    DateTime date,
    double latitude,
    double longitude, {
    int calculationMethod = 3,
  }) async {
    return PrayerTimesEntity(
      fajr: '05:00',
      sunrise: '06:20',
      dhuhr: '12:15',
      asr: '15:40',
      maghrib: '18:30',
      isha: '19:45',
      latitude: latitude,
      longitude: longitude,
      calculationMethod: calculationMethod,
    );
  }
}

class FakeSurahRepository implements SurahRepository {
  @override
  Future<Result<List<SurahEntity>>> getAllSurahs() => Result.guard(
    () => _legacyGetAllSurahs(),
    onError: (error, _) => UnexpectedFailure(cause: error),
  );

  Future<List<SurahEntity>> _legacyGetAllSurahs() async =>
      const <SurahEntity>[];

  @override
  Future<Result<SurahEntity>> getSurahByIndex(int index) async =>
      Err(ContentFailure(cause: UnimplementedError()));
}

class FakeAzkarRepository implements AzkarRepository {
  @override
  Future<Result<List<AzkarCategoryModel>>> getAllAzkar() async =>
      const Success(<AzkarCategoryModel>[]);
}

class FakeDuasRepository implements DuasRepository {
  @override
  Future<Result<List<AzkarCategoryModel>>> getAllDuas() async =>
      const Success(<AzkarCategoryModel>[]);
}

class FakeHadeathRepository implements HadeathRepository {
  @override
  Future<Result<List<HadeathEntity>>> getAllAhadeth() => Result.guard(
    () => _legacyGetAllAhadeth(),
    onError: (error, _) => UnexpectedFailure(cause: error),
  );

  Future<List<HadeathEntity>> _legacyGetAllAhadeth() async => <HadeathEntity>[];
}

/// Knows the next prayer without a location, a clock or a calculation.
class _NextPrayerKnown extends PrayerTimesProvider {
  _NextPrayerKnown({required super.repository});

  @override
  NextPrayer? get nextPrayer => NextPrayer(
    prayer: DailyPrayer.fajr,
    name: 'Fajr tomorrow',
    at: DateTime(2026, 12, 27, 5, 19),
    wallTime: DateTime(2026, 12, 27, 5, 19),
    isTomorrow: true,
    remaining: const Duration(hours: 10, minutes: 45),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Widget> buildHome({
    GoRouter? router,
    PrayerTimesProvider Function(PrayerTimesRepository)? prayers,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final prayerRepository = FakePrayerTimesRepository();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeProvider>(
          create: (_) => ThemeProvider(prefs: prefs),
        ),
        ChangeNotifierProvider<FavoritesProvider>(
          create: (_) => FavoritesProvider(prefs: prefs),
        ),
        ChangeNotifierProvider<BookmarkProvider>(
          create: (_) => BookmarkProvider(prefs: prefs),
        ),
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(
            prefs: prefs,
            alarmScheduler: FakeAlarmScheduler(),
            rescheduleTaskService: FakeRescheduleTaskService(),
          ),
        ),
        ChangeNotifierProvider<PrayerTimesProvider>(
          create: (_) =>
              prayers?.call(prayerRepository) ??
              PrayerTimesProvider(repository: prayerRepository),
        ),

        ChangeNotifierProvider<KhatmaProvider>(
          create: (_) =>
              KhatmaProvider(repository: KhatmaRepositoryImpl(prefs: prefs)),
        ),
        ChangeNotifierProvider<AzkarProvider>(
          create: (_) => AzkarProvider(repository: FakeAzkarRepository()),
        ),
        ChangeNotifierProvider<DuasProvider>(
          create: (_) => DuasProvider(repository: FakeDuasRepository()),
        ),
        ChangeNotifierProvider<HadeathProvider>(
          create: (_) => HadeathProvider(repository: FakeHadeathRepository()),
        ),
        Provider<SurahRepository>(create: (_) => FakeSurahRepository()),
      ],
      child: router == null
          ? const MaterialApp(home: HomeScreen())
          : MaterialApp.router(routerConfig: router),
    );
  }

  testWidgets('HomeScreen renders main sections', (tester) async {
    await tester.pumpWidget(await buildHome());
    await tester.pumpAndSettle();

    expect(find.text('سكينة'), findsOneWidget);
    expect(find.text('الورد الحالي'), findsOneWidget);
    expect(find.byIcon(Icons.segment), findsOneWidget);
  });

  testWidgets('Qibla drawer item closes drawer and opens the in-app route', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
        GoRoute(
          path: '/qibla',
          builder: (_, _) => const Scaffold(body: Text('Qibla route')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(await buildHome(router: router));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.segment));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('اتجاه القبلة'),
      300,
      scrollable: find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('اتجاه القبلة'));
    await tester.pumpAndSettle();
    expect(find.text('Qibla route'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(
      tester.state<ScaffoldState>(find.byType(Scaffold).first).isEndDrawerOpen,
      isFalse,
    );
  });

  testWidgets('Back closes the side menu, never the app', (tester) async {
    // Android 13 and later asks beforehand whether the app will handle Back.
    // A "no" while the menu is open closes the whole app.
    final answers = <bool?>[];
    var closed = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          answers.add(call.arguments as bool?);
        }
        if (call.method == 'SystemNavigator.pop') closed++;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(await buildHome());
    await tester.pumpAndSettle();
    ScaffoldState home() =>
        tester.state<ScaffoldState>(find.byType(Scaffold).first);

    await tester.tap(find.byIcon(Icons.segment));
    await tester.pumpAndSettle();
    expect(answers.last, isTrue);

    // Pressed twice in a hurry: the second one finds the menu closing.
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(home().isEndDrawerOpen, isFalse);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(closed, 0);
    expect(answers.last, isFalse);

    // Once it is closed, Back leaves the app as before.
    await tester.binding.handlePopRoute();
    expect(closed, 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  GoRouter settingsRouter() => GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
      GoRoute(
        path: '/settings',
        builder: (_, _) => const Scaffold(body: Text('Settings route')),
      ),
    ],
  );

  testWidgets('settings is the first item in the side menu', (tester) async {
    final router = settingsRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(await buildHome(router: router));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.segment));
    await tester.pumpAndSettle();
    final item = find.descendant(
      of: find.byType(Drawer),
      matching: find.text('الإعدادات'),
    );
    expect(item, findsOneWidget);
    await tester.tap(item);
    await tester.pumpAndSettle();
    expect(find.text('Settings route'), findsOneWidget);
  });

  testWidgets('HomeScreen opens drawer and shows settings sections', (
    tester,
  ) async {
    await tester.pumpWidget(await buildHome());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.segment));
    await tester.pumpAndSettle();

    expect(find.text('المزيد'), findsOneWidget);
    expect(find.text('قم بدعم التطبيق'), findsNothing);
    expect(find.text('الختمة الحالية'), findsOneWidget);
  });
  testWidgets('contact, share and rate lead somewhere', (tester) async {
    final shared = <Object?>[];
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(share, (
      call,
    ) async {
      shared.add((call.arguments as Map)['text']);
      return 'done';
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        share,
        null,
      ),
    );
    await tester.pumpWidget(await buildHome());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.segment));
    await tester.pumpAndSettle();
    final scrollable = find
        .descendant(of: find.byType(Drawer), matching: find.byType(Scrollable))
        .first;
    Future<void> tapItem(String title) async {
      final item = find.text(title);
      await tester.scrollUntilVisible(item, 200, scrollable: scrollable);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    for (final title in ['تواصل معنا', 'قيّم تطبيق سكينة']) {
      await tapItem(title);
      // Leaving the app is always the user's decision.
      expect(find.text('رابط خارجي'), findsOneWidget, reason: title);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
    }
    await tapItem('انشر التطبيق');
    expect(shared.single, contains(AppLinks.playStore));
    expect(tester.takeException(), isNull);
  });

  testWidgets('side menu has no settings that the settings page owns', (
    tester,
  ) async {
    await tester.pumpWidget(await buildHome());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.segment));
    await tester.pumpAndSettle();
    expect(find.byTooltip('الإعدادات'), findsNothing);
    final drawer = find.byType(Drawer);
    for (final duplicate in [
      'تفعيل الوضع الليلي',
      'منبه أذكار الصباح',
      'منبه أذكار المساء',
      'منبه سورة الملك',
      'منبه سورة البقرة',
      'الخصوصية ومصادر المحتوى',
      'إعدادات مواقيت الصلاة',
    ]) {
      expect(
        find.descendant(of: drawer, matching: find.text(duplicate)),
        findsNothing,
        reason: duplicate,
      );
    }
    expect(find.byKey(const Key('home-settings')), findsNothing);
  });

  testWidgets('with large text the header leaves room for the page', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      await buildHome(
        prayers: (repository) => _NextPrayerKnown(repository: repository),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Fajr tomorrow'), findsOneWidget);
    final double header = tester
        .getRect(find.byType(FlexibleSpaceBar).first)
        .bottom;
    expect(header, lessThan(640 * 0.6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('on a tablet the sections fill two rows', (tester) async {
    tester.view
      ..physicalSize = const Size(800, 1280)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(await buildHome());
    await tester.pumpAndSettle();
    final Finder grid = find.byType(SliverGrid);
    await tester.scrollUntilVisible(
      grid,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final tiles = find.descendant(of: grid, matching: find.byType(Pressable));
    expect(tiles, findsNWidgets(10));
    final rows = {
      for (final tile in tiles.evaluate())
        (tile.renderObject! as RenderBox).localToGlobal(Offset.zero).dy.round(),
    };
    expect(rows, hasLength(2));
  });
}
