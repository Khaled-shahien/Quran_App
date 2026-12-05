import 'package:sakina_app/features/prayers/domain/prayer_time_adjustments.dart';
import 'package:sakina_app/features/prayers/domain/prayer_calculation_policy.dart';
import 'package:sakina_app/core/result/result.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';

import 'package:sakina_app/features/prayers/domain/entities/adhan_settings.dart';
import 'package:sakina_app/features/prayers/domain/entities/prayer_times_entity.dart';
import 'package:sakina_app/features/prayers/domain/repositories/prayer_times_repository.dart';
import 'package:sakina_app/features/prayers/presentation/providers/prayer_times_provider.dart';
import 'package:sakina_app/features/prayers/presentation/screens/prayer_times_screen.dart';

class FlakyPrayerTimesRepository implements PrayerTimesRepository {
  int calls = 0;

  @override
  Future<Result<PrayerTimesEntity>> getPrayerTimes(
    DateTime date,
    double latitude,
    double longitude, {
    int calculationMethod = 5,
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
    int calculationMethod = 5,
  }) async {
    calls++;
    await Future<void>.delayed(const Duration(milliseconds: 200));

    if (calls == 1) {
      throw Exception('temporary network failure');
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

/// 10:00 on the device: after Fajr and before Dhuhr, so the countdown
/// header shows Dhuhr (12:10). With the wall clock the header showed
/// tomorrow's Fajr («05:00») after Isha and the time checks below found
/// it twice. The fake times carry no zone, so device-local time is right.
class _MorningClock implements PrayerTimesClock {
  @override
  DateTime now() => DateTime(2026, 11, 18, 10);
}

/// Pumps frames until [condition] holds. `pumpAndSettle` alone is not
/// enough: with reduced motion (CI emulators disable animations) the loader
/// stops animating, so it returns before the repository's delayed future
/// completes and the screen is still loading.
Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Condition not met within $timeout');
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {});

  testWidgets('Prayer flow: load -> error -> retry -> display', (tester) async {
    final repository = FlakyPrayerTimesRepository();
    final provider = PrayerTimesProvider(
      repository: repository,
      clock: _MorningClock(),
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

    await pumpUntil(
      tester,
      () => find.text('تعذر عرض مواقيت الصلاة').evaluate().isNotEmpty,
    );
    expect(find.text('تعذر عرض مواقيت الصلاة'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);

    await tester.tap(find.text('إعادة المحاولة'));
    // The failed load, then today and tomorrow (the next prayer after
    // Isha is tomorrow's Fajr).
    await pumpUntil(
      tester,
      () =>
          repository.calls >= 3 &&
          find.text('مواقيت اليوم').evaluate().isNotEmpty,
    );

    expect(find.text('مواقيت اليوم'), findsOneWidget);
    expect(provider.nextPrayer?.prayer, DailyPrayer.dhuhr);
    expect(find.text('الفجر'), findsOneWidget);
    expect(find.text('العشاء'), findsOneWidget);
    expect(find.textContaining('05:00'), findsOneWidget);
    expect(find.textContaining('07:20'), findsOneWidget);
    expect(repository.calls, 3);
  });
}
