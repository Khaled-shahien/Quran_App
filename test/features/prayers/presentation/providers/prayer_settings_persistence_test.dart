import 'package:sakina_app/features/prayers/domain/prayer_time_adjustments.dart';
import 'package:sakina_app/features/prayers/domain/entities/adhan_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/core/result/result.dart';
import 'package:sakina_app/features/prayers/domain/entities/prayer_times_entity.dart';
import 'package:sakina_app/features/prayers/domain/prayer_calculation_policy.dart';
import 'package:sakina_app/features/prayers/domain/prayer_city.dart';
import 'package:sakina_app/features/prayers/domain/repositories/prayer_times_repository.dart';
import 'package:sakina_app/features/prayers/domain/services/prayer_notification_scheduler.dart';
import 'package:sakina_app/features/prayers/presentation/prayer_labels.dart';
import 'package:sakina_app/features/prayers/presentation/providers/prayer_times_provider.dart';
import 'package:sakina_app/l10n/localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CapturingRepository implements PrayerTimesRepository {
  _CapturingRepository({this.isha = '19:30'});

  final String isha;
  final zones = <String?>[];
  final madhabs = <AsrMadhab>[];
  final methods = <int>[];
  final adjustments = <PrayerTimeAdjustments>[];

  @override
  Future<Result<PrayerTimesEntity>> getPrayerTimes(
    DateTime date,
    double latitude,
    double longitude, {
    int calculationMethod = PrayerCalculationPolicy.defaultMethod,
    AsrMadhab madhab = AsrMadhab.standard,
    String? timeZone,
    PrayerTimeAdjustments adjustments = PrayerTimeAdjustments.none,
  }) async {
    zones.add(timeZone);
    madhabs.add(madhab);
    methods.add(calculationMethod);
    this.adjustments.add(adjustments);
    return Success(
      PrayerTimesEntity(
        fajr: '05:00',
        sunrise: '06:20',
        dhuhr: '12:00',
        asr: '15:00',
        maghrib: '18:00',
        isha: isha,
        timezone: timeZone ?? 'Africa/Cairo',
      ),
    );
  }
}

class _DaysPlanned implements PrayerNotificationScheduler {
  final List<int> days = [];

  @override
  Future<void> cancelPrayerNotifications() async {}

  @override
  Future<void> schedulePrayerNotifications({
    required PrayerTimesEntity prayerTimes,
    required DateTime date,
  }) async => days.add(date.day);
}

void main() {
  late SharedPreferences prefs;
  late _CapturingRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repository = _CapturingRepository();
  });

  PrayerTimesProvider provider() =>
      PrayerTimesProvider(repository: repository, preferences: prefs);

  test('a catalog city timezone is used and survives restart', () async {
    await provider().selectLocation(
      24.68773,
      46.72185,
      'الرياض',
      PrayerCalculationPolicy.ummAlQura,
      timeZone: 'Asia/Riyadh',
    );
    expect(repository.zones.last, 'Asia/Riyadh');
    expect(prefs.getString(prayerTimeZonePreferenceKey), 'Asia/Riyadh');

    final restarted = provider();
    expect(restarted.selectedTimeZone, 'Asia/Riyadh');
    await restarted.fetchTodayForCurrentLocation();
    expect(repository.zones.last, 'Asia/Riyadh');
  });

  test('typed coordinates clear a previous city timezone', () async {
    final p = provider();
    await p.selectLocation(24.7, 46.7, 'الرياض', 4, timeZone: 'Asia/Riyadh');
    await p.selectLocation(30.0, 31.0, 'موقع', 5);

    expect(p.selectedTimeZone, isNull);
    expect(prefs.containsKey(prayerTimeZonePreferenceKey), isFalse);
    expect(repository.zones.last, isNull, reason: 'device zone is used');
  });

  test('minute adjustments persist, recalculate and survive restart', () async {
    final p = provider();
    await p.selectLocation(30.0444, 31.2357, 'القاهرة', 5);
    const next = PrayerTimeAdjustments({PrayerTimeKind.maghrib: 2});

    await p.setAdjustments(next);

    expect(repository.adjustments.last, next);
    expect(PrayerTimeAdjustments.read(prefs), next);
    expect(provider().adjustments, next);
  });

  test('changing only the method persists it and recalculates', () async {
    final p = provider();
    await p.selectLocation(30.0444, 31.2357, 'القاهرة', 5);

    await p.setCalculationMethod(PrayerCalculationPolicy.jordan);

    expect(repository.methods.last, PrayerCalculationPolicy.jordan);
    expect(prefs.getInt('prayer_method'), PrayerCalculationPolicy.jordan);
    final calls = repository.methods.length;
    await p.setCalculationMethod(999);
    expect(repository.methods.length, calls, reason: 'unknown id ignored');
  });

  test('Asr madhab defaults to the majority view', () {
    expect(provider().asrMadhab, AsrMadhab.standard);
  });

  test('changing the Asr madhab persists and recalculates', () async {
    final p = provider();
    await p.selectLocation(30.0444, 31.2357, 'القاهرة', 5);
    final callsBefore = repository.madhabs.length;

    await p.setAsrMadhab(AsrMadhab.hanafi);

    expect(repository.madhabs.length, greaterThan(callsBefore));
    expect(repository.madhabs.last, AsrMadhab.hanafi);
    expect(provider().asrMadhab, AsrMadhab.hanafi);
  });

  nextPrayerTests();
}

class _Clock implements PrayerTimesClock {
  _Clock(this.value);
  DateTime value;
  @override
  DateTime now() => value;
}

void nextPrayerTests() {
  group('nextPrayer', () {
    late _Clock clock;
    late PrayerTimesProvider provider;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      clock = _Clock(DateTime.utc(2026, 11, 5, 10)); // 12:00 in Cairo
      provider = PrayerTimesProvider(
        repository: _CapturingRepository(),
        preferences: await SharedPreferences.getInstance(),
        clock: clock,
      );
      await provider.selectLocation(
        30.0444,
        31.2357,
        'القاهرة',
        5,
        timeZone: 'Africa/Cairo',
      );
    });

    test('is the next prayer later today', () {
      final next = provider.nextPrayer!;
      expect(next.isTomorrow, isFalse);
      expect(next.prayer, DailyPrayer.asr);
      expect(next.wallTime.hour, 15); // Asr at 15:00 in the fake times
      expect(next.remaining, const Duration(hours: 3));
    });

    test('after Isha it is tomorrow\'s Fajr with a real countdown', () {
      clock.value = DateTime.utc(2026, 11, 5, 20); // 22:00 in Cairo
      final next = provider.nextPrayer!;
      expect(next.isTomorrow, isTrue);
      // Its display name differs from today's Fajr ("الفجر غداً"), so the
      // settings lookup must use the prayer itself (audit ARCH-02).
      expect(next.prayer, DailyPrayer.fajr);
      expect(next.name, isNot(next.prayer.name));
      expect(next.wallTime.day, 6);
      expect(next.wallTime.hour, 5);
      expect(next.remaining, const Duration(hours: 7));
      expect(provider.getCurrentAndNextPrayer()['nextTime'], isNot('--:--'));
    });

    // Maghrib 18:00 and Fajr 05:00 in the fake times: eleven hours.
    test('the night is the one now running until Fajr', () async {
      expect(provider.night!.middle.day, 5);
      expect(provider.night!.middle.hour, 23);
      expect(provider.night!.lastThird.day, 6);
      expect(provider.night!.lastThird.hour, 1);

      clock.value = DateTime.utc(2026, 11, 5, 23); // 01:00 the next day
      await provider.fetchTodayForCurrentLocation();
      expect(provider.night!.lastThird.day, 6);

      clock.value = DateTime.utc(2026, 11, 6, 4); // 06:00, after Fajr
      expect(provider.night!.lastThird.day, 7);
    });

    test('an Isha after midnight stays next until it comes', () async {
      final late = PrayerTimesProvider(
        repository: _CapturingRepository(isha: '00:24'),
        preferences: await SharedPreferences.getInstance(),
        clock: clock,
      );
      addTearDown(late.dispose);
      clock.value = DateTime.utc(2026, 11, 5, 21); // 23:00 in Cairo
      await late.fetchTodayForCurrentLocation();
      var next = late.nextPrayer!;
      expect(next.prayer, DailyPrayer.isha);
      expect(next.remaining, const Duration(hours: 1, minutes: 24));
      expect(next.isTomorrow, isFalse);
      expect(
        late.getCurrentAndNextPrayer()['nextName'],
        appL10n.prayerName(DailyPrayer.isha),
      );

      // The app is opened again ten minutes into the new day.
      clock.value = DateTime.utc(2026, 11, 5, 22, 10);
      await late.fetchTodayForCurrentLocation();
      next = late.nextPrayer!;
      expect(next.prayer, DailyPrayer.isha);
      expect(next.remaining, const Duration(minutes: 14));

      clock.value = DateTime.utc(2026, 11, 5, 22, 30);
      expect(late.nextPrayer!.prayer, DailyPrayer.fajr);
      expect(late.nextPrayer!.isTomorrow, isFalse);
    });

    // Planning starts from nothing when alerts are switched or the place
    // changes: the Isha still to come was lost.
    test('and is planned again as long as it is to come', () async {
      final scheduler = _DaysPlanned();
      final late = PrayerTimesProvider(
        repository: _CapturingRepository(isha: '00:24'),
        preferences: await SharedPreferences.getInstance(),
        clock: clock,
        notificationScheduler: scheduler,
      );
      addTearDown(late.dispose);
      clock.value = DateTime.utc(2026, 11, 5, 22, 10); // 00:10 on the 6th
      await late.fetchTodayForCurrentLocation();
      expect(scheduler.days, [5, 6]);

      scheduler.days.clear();
      clock.value = DateTime.utc(2026, 11, 5, 22, 30); // 00:30, after Isha
      await late.replanAlerts();
      expect(scheduler.days, [6]);
    });
  });

  group('the language of a place', () {
    const cairo = PrayerCity(
      name: 'القاهرة',
      country: 'مصر',
      englishName: 'Cairo',
      latitude: 30.0444,
      longitude: 31.2357,
      timeZone: 'Africa/Cairo',
      countryCode: 'EG',
    );
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });
    tearDown(() => AppLanguage.set('ar'));

    PrayerTimesProvider provider() {
      final p = PrayerTimesProvider(
        repository: _CapturingRepository(),
        preferences: prefs,
        nearestCity: (_, _) async => const CityMatch(
          city: cairo,
          distanceMeters: 0,
          proximity: CityProximity.inCity,
        ),
      );
      addTearDown(p.dispose);
      return p;
    }

    test('a listed city is named again in the new language', () async {
      await provider().selectLocation(
        cairo.latitude,
        cairo.longitude,
        cairo.labelIn(appL10n),
        5,
      );
      AppLanguage.set('en');
      final p = provider();
      expect(p.locationLabel, 'القاهرة، مصر');
      await p.updateLocationCountry();
      expect(p.locationLabel, 'Cairo, Egypt');
      expect(p.locationCountryName, 'Egypt');
      expect(prefs.getString('prayer_location_label'), 'Cairo, Egypt');
    });

    test('so is one that version 1.0.0 saved in Arabic', () async {
      for (final old in ['القاهرة, مصر', 'Near القاهرة']) {
        await provider().selectLocation(
          cairo.latitude,
          cairo.longitude,
          old,
          5,
        );
        AppLanguage.set('en');
        final p = provider();
        await p.updateLocationCountry();
        expect(p.locationLabel, 'Cairo, Egypt');
        AppLanguage.set('ar');
      }
    });

    test('a name the user typed is kept', () async {
      await provider().selectLocation(
        cairo.latitude,
        cairo.longitude,
        'بيتي',
        5,
      );
      AppLanguage.set('en');
      final p = provider();
      await p.updateLocationCountry();
      expect(p.locationLabel, 'بيتي');
    });

    test('method names follow it too', () {
      final arabic = {...PrayerCalculationPolicy.methods};
      AppLanguage.set('en');
      expect(PrayerCalculationPolicy.methods.keys, arabic.keys);
      expect(
        PrayerCalculationPolicy.methods.values.any(arabic.containsValue),
        isFalse,
      );
    });
  });
}
