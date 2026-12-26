import 'package:sakina_app/features/prayers/domain/prayer_time_adjustments.dart';
import 'package:sakina_app/features/prayers/data/prayer_city_catalog.dart';
import 'package:sakina_app/features/prayers/domain/prayer_calculation_policy.dart';
import 'package:sakina_app/core/result/result.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'dart:async';

import 'package:sakina_app/core/services/location_access_service.dart';
import 'package:sakina_app/core/widgets/pulse_loader.dart';
import 'package:sakina_app/features/prayers/domain/services/prayer_notification_scheduler.dart';
import 'package:sakina_app/features/prayers/domain/entities/prayer_times_entity.dart';
import 'package:sakina_app/features/prayers/domain/repositories/prayer_times_repository.dart';
import 'package:sakina_app/features/prayers/presentation/providers/prayer_times_provider.dart';
import 'package:sakina_app/features/prayers/presentation/screens/prayer_times_screen.dart';

class FakePrayerTimesRepository implements PrayerTimesRepository {
  FakePrayerTimesRepository({this.shouldThrow = false});

  final bool shouldThrow;
  int calls = 0;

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
    calls++;
    if (shouldThrow) {
      throw Exception('network failed');
    }

    return PrayerTimesEntity(
      fajr: '05:00',
      sunrise: '06:20',
      dhuhr: '12:10',
      asr: '15:30',
      maghrib: '18:05',
      isha: '19:20',
      latitude: latitude,
      longitude: longitude,
      calculationMethod: calculationMethod,
    );
  }
}

class DelayedPrayerTimesRepository implements PrayerTimesRepository {
  DelayedPrayerTimesRepository({required this.completer});

  final Completer<void> completer;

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
    await completer.future;
    return PrayerTimesEntity(
      fajr: '05:11',
      sunrise: '06:25',
      dhuhr: '12:15',
      asr: '15:35',
      maghrib: '18:07',
      isha: '19:21',
      latitude: latitude,
      longitude: longitude,
      calculationMethod: calculationMethod,
    );
  }
}

class _MiddayClock implements PrayerTimesClock {
  @override
  DateTime now() => DateTime(2026, 3, 24, 13);
}

class FlakyPrayerTimesRepository implements PrayerTimesRepository {
  int calls = 0;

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
    calls++;
    if (calls == 1) {
      throw Exception('first call failed');
    }
    return PrayerTimesEntity(
      fajr: '05:02',
      sunrise: '06:21',
      dhuhr: '12:12',
      asr: '15:31',
      maghrib: '18:06',
      isha: '19:22',
      latitude: latitude,
      longitude: longitude,
      calculationMethod: calculationMethod,
    );
  }
}

class _Refused implements PrayerLocationService {
  const _Refused(this.access);
  final LocationAccessStatus access;

  @override
  Future<Coordinates> getCurrentCoordinates() async =>
      throw PrayerLocationException('refused: ${access.name}', access: access);
}

class _AskedForLocation extends IdlePrayerTimesProvider {
  _AskedForLocation({required super.repository});
  int asked = 0;

  @override
  Future<void> useDeviceLocation() async => asked++;
}

class IdlePrayerTimesProvider extends PrayerTimesProvider {
  IdlePrayerTimesProvider({required super.repository});

  @override
  Future<void> fetchTodayForCurrentLocation({
    int calculationMethod = 5,
  }) async {}

  @override
  bool get isLoading => false;

  @override
  bool get hasError => false;

  @override
  bool get hasData => false;

  @override
  String? get errorMessage => null;

  @override
  Map<String, String> getMainPrayerTimes() => <String, String>{};
}

class FailingCancellationScheduler extends NoopPrayerNotificationScheduler {
  @override
  Future<void> cancelPrayerNotifications() async {
    throw StateError('Cancellation unavailable');
  }
}

void main() {
  // Read once outside the test clock, which never finishes a real file read.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PrayerCityCatalog.bundled.cities();
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {});

  for (final brightness in Brightness.values) {
    testWidgets('manual save error is visible in RTL $brightness', (
      tester,
    ) async {
      final provider = PrayerTimesProvider(
        repository: FakePrayerTimesRepository(),
        locationService: const FixedPrayerLocationService(
          latitude: 30,
          longitude: 31,
        ),
        notificationScheduler: FailingCancellationScheduler(),
      );
      addTearDown(provider.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<PrayerTimesProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: PrayerTimesScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await provider.selectLocation(21.4, 39.8, 'مكة', 4);
      await tester.pumpAndSettle();
      expect(
        find.text('تعذر حفظ موقع الصلاة. أعد اختيار الموقع وحاول مرة أخرى.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('renders successful prayer times list', (tester) async {
    final repository = FakePrayerTimesRepository();
    final provider = PrayerTimesProvider(
      repository: repository,
      locationService: const FixedPrayerLocationService(
        latitude: 30,
        longitude: 31,
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<PrayerTimesProvider>.value(
        value: provider,
        child: const MaterialApp(home: PrayerTimesScreen()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('أوقات الصلاة'), findsOneWidget);
    expect(find.text('مواقيت اليوم'), findsOneWidget);
    expect(find.text('الفجر'), findsOneWidget);
    expect(find.text('الظهر'), findsOneWidget);
    expect(find.textContaining('05:00'), findsAtLeastNWidgets(1));
    expect(find.byKey(const Key('night-times')), findsOneWidget);
    // The day's times come before how they were calculated.
    expect(
      tester.getTopLeft(find.text('مواقيت اليوم')).dy,
      lessThan(tester.getTopLeft(find.byIcon(Icons.refresh_rounded)).dy),
    );
    expect(repository.calls, greaterThanOrEqualTo(1));
  });

  testWidgets('renders error state and retry action', (tester) async {
    final repository = FakePrayerTimesRepository(shouldThrow: true);
    final provider = PrayerTimesProvider(
      repository: repository,
      locationService: const FixedPrayerLocationService(
        latitude: 30,
        longitude: 31,
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<PrayerTimesProvider>.value(
        value: provider,
        child: const MaterialApp(home: PrayerTimesScreen()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('تعذر عرض مواقيت الصلاة'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);

    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();

    expect(repository.calls, greaterThanOrEqualTo(2));
  });

  testWidgets('shows loading indicator while fetch is pending', (tester) async {
    final completer = Completer<void>();
    final repository = DelayedPrayerTimesRepository(completer: completer);
    final provider = PrayerTimesProvider(
      repository: repository,
      locationService: const FixedPrayerLocationService(
        latitude: 30,
        longitude: 31,
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<PrayerTimesProvider>.value(
        value: provider,
        child: const MaterialApp(home: PrayerTimesScreen()),
      ),
    );

    await tester.pump();
    expect(find.byType(PulseLoader), findsOneWidget);

    completer.complete();
    await tester.pumpAndSettle();
    expect(find.text('مواقيت اليوم'), findsOneWidget);
  });

  testWidgets('renders all Arabic prayer names in success state', (
    tester,
  ) async {
    final repository = FakePrayerTimesRepository();
    final provider = PrayerTimesProvider(
      repository: repository,
      locationService: const FixedPrayerLocationService(
        latitude: 30,
        longitude: 31,
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<PrayerTimesProvider>.value(
        value: provider,
        child: const MaterialApp(home: PrayerTimesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('الفجر'), findsOneWidget);
    expect(find.text('الشروق'), findsOneWidget);
    expect(find.text('الظهر'), findsOneWidget);
    expect(find.text('العصر'), findsOneWidget);
    expect(find.text('المغرب'), findsOneWidget);
    expect(find.text('العشاء'), findsOneWidget);
  });

  testWidgets('renders no-data branch when provider stays idle', (
    tester,
  ) async {
    final provider = IdlePrayerTimesProvider(
      repository: FakePrayerTimesRepository(),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<PrayerTimesProvider>.value(
        value: provider,
        child: const MaterialApp(home: PrayerTimesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('حدد موقعك لعرض المواقيت'), findsOneWidget);
  });

  testWidgets('without a location the page offers both ways to set one', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final provider = _AskedForLocation(repository: FakePrayerTimesRepository());
    await tester.pumpWidget(
      ChangeNotifierProvider<PrayerTimesProvider>.value(
        value: provider,
        child: const MaterialApp(home: PrayerTimesScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final gps = find.text('تفعيل الموقع');
    await tester.ensureVisible(gps);
    await tester.pumpAndSettle();
    await tester.tap(gps);
    await tester.pump();
    expect(provider.asked, 1);
    await tester.pump(const Duration(seconds: 10)); // the notice leaves
    await tester.pumpAndSettle();

    final city = find.text('اختيار المدينة يدويًا');
    await tester.ensureVisible(city);
    await tester.pumpAndSettle();
    await tester.tap(city);
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
  });

  for (final (access, action) in [
    (LocationAccessStatus.denied, 'تفعيل الموقع'),
    (LocationAccessStatus.permanentlyDenied, 'فتح الإعدادات'),
    (LocationAccessStatus.servicesDisabled, 'فتح إعدادات الموقع'),
  ]) {
    testWidgets('after a refusal (${access.name}) both ways stay', (
      tester,
    ) async {
      final provider = PrayerTimesProvider(
        repository: FakePrayerTimesRepository(),
        deviceLocationService: _Refused(access),
      );
      addTearDown(provider.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<PrayerTimesProvider>.value(
          value: provider,
          child: const MaterialApp(home: PrayerTimesScreen()),
        ),
      );
      await tester.pumpAndSettle();
      unawaited(provider.useDeviceLocation());
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('تعذر عرض مواقيت الصلاة'), findsNothing);
      expect(find.text('refused: ${access.name}'), findsOneWidget);
      expect(find.text(action), findsOneWidget);
      expect(find.text('اختيار المدينة يدويًا'), findsOneWidget);
    });
  }

  testWidgets('retry recovers from first failure to success', (tester) async {
    final repository = FlakyPrayerTimesRepository();
    final provider = PrayerTimesProvider(
      repository: repository,
      locationService: const FixedPrayerLocationService(
        latitude: 30,
        longitude: 31,
      ),
      // By day: before Fajr yesterday's times are read as well.
      clock: _MiddayClock(),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<PrayerTimesProvider>.value(
        value: provider,
        child: const MaterialApp(home: PrayerTimesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('تعذر عرض مواقيت الصلاة'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();

    expect(find.text('مواقيت اليوم'), findsOneWidget);
    expect(find.text('الفجر'), findsOneWidget);
    // Failed attempt (today only), then success (today + tomorrow's Fajr).
    expect(repository.calls, 3);
  });

  testWidgets('renders current date header in content card', (tester) async {
    final repository = FakePrayerTimesRepository();
    final provider = PrayerTimesProvider(
      repository: repository,
      locationService: const FixedPrayerLocationService(
        latitude: 30,
        longitude: 31,
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<PrayerTimesProvider>.value(
        value: provider,
        child: const MaterialApp(home: PrayerTimesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final expectedDate = '${now.day}/${now.month}/${now.year}';
    expect(find.text(expectedDate), findsOneWidget);
  });
}
