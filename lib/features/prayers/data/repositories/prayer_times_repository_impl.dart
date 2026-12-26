import 'dart:math' as math;

import 'package:adhan_dart/adhan_dart.dart' as adhan;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:sakina_app/core/result/result.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/entities/prayer_times_entity.dart';
import '../../domain/prayer_calculation_policy.dart';
import '../../domain/prayer_time_adjustments.dart';
import '../../domain/repositories/prayer_times_repository.dart';

/// Device timezone lookup, injectable for tests and background isolates.
typedef DeviceTimeZoneProvider = Future<String> Function();

Future<String> _platformTimeZone() => FlutterTimezone.getLocalTimezone();

/// Calculates prayer times on the device with `adhan_dart`. No network.
class PrayerTimesRepositoryImpl implements PrayerTimesRepository {
  PrayerTimesRepositoryImpl({
    DeviceTimeZoneProvider? deviceTimeZone,
    DateTime Function()? clock,
  }) : _deviceTimeZone = deviceTimeZone ?? _platformTimeZone,
       _clock = clock ?? DateTime.now;

  final DeviceTimeZoneProvider _deviceTimeZone;
  final DateTime Function() _clock;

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
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180 ||
        !PrayerCalculationPolicy.methods.containsKey(calculationMethod)) {
      return Err(
        UnexpectedFailure(cause: ArgumentError('Invalid prayer configuration')),
      );
    }
    try {
      if (!tz.timeZoneDatabase.isInitialized) tzdata.initializeTimeZones();
      final String zoneName = timeZone ?? await _deviceTimeZone();
      final tz.Location location = tz.getLocation(zoneName);
      return Success(
        calculate(
          date: date,
          latitude: latitude,
          longitude: longitude,
          calculationMethod: calculationMethod,
          madhab: madhab,
          location: location,
          adjustments: adjustments,
          fetchedAt: _clock(),
        ),
      );
    } catch (error) {
      return Err(UnexpectedFailure(cause: error));
    }
  }

  /// Pure calculation, exposed for reference-time tests.
  static PrayerTimesEntity calculate({
    required DateTime date,
    required double latitude,
    required double longitude,
    required int calculationMethod,
    required AsrMadhab madhab,
    required tz.Location location,
    PrayerTimeAdjustments adjustments = PrayerTimeAdjustments.none,
    DateTime? fetchedAt,
  }) {
    final coordinates = adhan.Coordinates(
      latitudeWithSunrise(latitude, date),
      longitude,
    );
    final params = parametersFor(
      calculationMethod,
      date: date,
      madhab: madhab,
      coordinates: coordinates,
      adjustments: adjustments,
    );

    final times = adhan.PrayerTimes(
      // adhan_dart only reads the calendar day; times come back in UTC.
      date: DateTime.utc(date.year, date.month, date.day),
      coordinates: coordinates,
      calculationParameters: params,
    );

    // The minutes added to a time by the method and by the user.
    Duration shift(adhan.Prayer prayer) => Duration(
      minutes:
          (params.adjustments[prayer] ?? 0) +
          (params.methodAdjustments[prayer] ?? 0),
    );
    final DateTime asr = latitude.abs() < _nearThePole
        ? times.asr
        : _asrNearThePole(
            times.dhuhr.subtract(shift(adhan.Prayer.dhuhr)),
            coordinates.latitude,
            madhab,
          ).add(shift(adhan.Prayer.asr));

    String wall(DateTime utc) {
      final local = tz.TZDateTime.from(utc, location);
      return '${local.hour.toString().padLeft(2, '0')}:'
          '${local.minute.toString().padLeft(2, '0')}';
    }

    return PrayerTimesEntity(
      fetchedAt: fetchedAt,
      fajr: wall(times.fajr),
      sunrise: wall(times.sunrise),
      dhuhr: wall(times.dhuhr),
      asr: wall(asr),
      maghrib: wall(times.maghrib),
      isha: wall(times.isha),
      latitude: latitude,
      longitude: longitude,
      timezone: location.name,
      calculationMethod: calculationMethod,
    );
  }

  /// [latitude], or during the weeks when the sun does not rise or does not
  /// set there (Murmansk, Tromsø) the nearest latitude with a real day and a
  /// real night. Without them there is no Maghrib to calculate from, and
  /// adhan_dart returns meaningless times instead of saying so.
  static double latitudeWithSunrise(double latitude, DateTime date) {
    if (latitude.abs() < _nearThePole) return latitude;
    double usable = latitude.abs();
    for (var day = -1; day <= 1; day++) {
      final double declination = _solarDeclination(
        DateTime.utc(date.year, date.month, date.day + day),
      );
      while (!_sunRisesAndSets(usable, declination * latitude.sign)) {
        usable -= 0.1;
      }
    }
    return usable * latitude.sign;
  }

  static const double _radians = math.pi / 180;
  static const double _nearThePole = 65;

  /// At the horizon the sun's centre is 50 arc minutes below it.
  static final double _horizon = math.sin(-50 / 60 * _radians);

  static bool _sunRisesAndSets(double latitude, double declination) {
    final double phi = latitude * _radians;
    final double delta = declination * _radians;
    final double cosHourAngle =
        (_horizon - math.sin(phi) * math.sin(delta)) /
        (math.cos(phi) * math.cos(delta));
    // Cosine of half the day: at least 3 hours of day, 1 hour of night.
    return cosHourAngle <= 0.924 && cosHourAngle >= -0.99;
  }

  /// The sun's declination in degrees, to about a hundredth of a degree
  /// (low-precision formula of the Astronomical Almanac).
  static double _solarDeclination(DateTime day) {
    final double n = day.difference(DateTime.utc(2000, 1, 1, 12)).inHours / 24;
    final double g = (357.528 + 0.9856003 * n) * _radians;
    final double longitude =
        (280.460 +
            0.9856474 * n +
            1.915 * math.sin(g) +
            0.020 * math.sin(2 * g)) *
        _radians;
    return math.asin(math.sin(23.439 * _radians) * math.sin(longitude)) /
        _radians;
  }

  /// Asr where the sun stays close to the horizon. adhan_dart corrects its
  /// first estimate only once, which there can be hours off; solving for the
  /// hour angle directly is exact. [noon] is the sun's transit.
  static DateTime _asrNearThePole(
    DateTime noon,
    double latitude,
    AsrMadhab madhab,
  ) {
    final int shadow = madhab == AsrMadhab.hanafi ? 2 : 1;
    final double declination = _solarDeclination(noon) * _radians;
    final double phi = latitude * _radians;
    final double altitude = math.atan(
      1 / (shadow + math.tan((phi - declination).abs())),
    );
    final double cosHourAngle =
        (math.sin(altitude) - math.sin(phi) * math.sin(declination)) /
        (math.cos(phi) * math.cos(declination));
    final double hours =
        math.acos(cosHourAngle.clamp(-1.0, 1.0)) / _radians / 15;
    return noon.add(Duration(seconds: (hours * 3600).round()));
  }

  /// The full calculation settings for [method] on [date], exposed so the
  /// "how are my times calculated" sheet shows exactly what is used.
  static adhan.CalculationParameters parametersFor(
    int method, {
    required DateTime date,
    AsrMadhab madhab = AsrMadhab.standard,
    adhan.Coordinates? coordinates,
    PrayerTimeAdjustments adjustments = PrayerTimeAdjustments.none,
  }) {
    final adhan.CalculationParameters params = _base(method);
    // Umm al-Qura: Isha is 120 minutes after Maghrib in Ramadan instead of
    // 90, as in the official Umm al-Qura timetable.
    if (method == PrayerCalculationPolicy.ummAlQura && isRamadan(date)) {
      params.ishaInterval = 120;
    }
    params.madhab = madhab == AsrMadhab.hanafi
        ? adhan.Madhab.hanafi
        : adhan.Madhab.shafi;
    if (coordinates != null) {
      params.highLatitudeRule = adhan.HighLatitudeRule.recommended(coordinates);
    }
    params.polarCircleResolution = adhan.PolarCircleResolution.aqrabYaum;
    params.adjustments = {
      adhan.Prayer.fajr: adjustments.of(PrayerTimeKind.fajr),
      adhan.Prayer.sunrise: adjustments.of(PrayerTimeKind.sunrise),
      adhan.Prayer.dhuhr: adjustments.of(PrayerTimeKind.dhuhr),
      adhan.Prayer.asr: adjustments.of(PrayerTimeKind.asr),
      adhan.Prayer.maghrib: adjustments.of(PrayerTimeKind.maghrib),
      adhan.Prayer.isha: adjustments.of(PrayerTimeKind.isha),
    };
    return params;
  }

  /// Whether the calendar [date] falls in Ramadan by the Umm al-Qura
  /// calendar of the hijri package.
  static bool isRamadan(DateTime date) =>
      HijriCalendar.fromDate(
        DateTime(date.year, date.month, date.day),
      ).hMonth ==
      9;

  static adhan.CalculationParameters _base(int method) => switch (method) {
    PrayerCalculationPolicy.karachi =>
      adhan.CalculationMethodParameters.karachi(),
    PrayerCalculationPolicy.northAmerica =>
      adhan.CalculationMethodParameters.northAmerica(),
    PrayerCalculationPolicy.muslimWorldLeague =>
      adhan.CalculationMethodParameters.muslimWorldLeague(),
    PrayerCalculationPolicy.ummAlQura =>
      adhan.CalculationMethodParameters.ummAlQura(),
    PrayerCalculationPolicy.gulfRegion =>
      adhan.CalculationMethodParameters.gulfRegion(),
    PrayerCalculationPolicy.kuwait =>
      adhan.CalculationMethodParameters.kuwait(),
    PrayerCalculationPolicy.qatar => adhan.CalculationMethodParameters.qatar(),
    PrayerCalculationPolicy.singapore =>
      adhan.CalculationMethodParameters.singapore(),
    PrayerCalculationPolicy.france =>
      adhan.CalculationMethodParameters.france(),
    PrayerCalculationPolicy.turkiye =>
      adhan.CalculationMethodParameters.turkiye(),
    PrayerCalculationPolicy.russia =>
      adhan.CalculationMethodParameters.russia(),
    PrayerCalculationPolicy.moonsightingCommittee =>
      adhan.CalculationMethodParameters.moonsightingCommittee(),
    PrayerCalculationPolicy.dubai => adhan.CalculationMethodParameters.dubai(),
    PrayerCalculationPolicy.tunisia =>
      adhan.CalculationMethodParameters.tunisia(),
    PrayerCalculationPolicy.algeria =>
      adhan.CalculationMethodParameters.algerian(),
    PrayerCalculationPolicy.indonesia =>
      adhan.CalculationMethodParameters.indonesian(),
    PrayerCalculationPolicy.morocco =>
      adhan.CalculationMethodParameters.morocco(),
    PrayerCalculationPolicy.portugal =>
      adhan.CalculationMethodParameters.portugal(),
    PrayerCalculationPolicy.jordan =>
      adhan.CalculationMethodParameters.jordan(),
    _ => adhan.CalculationMethodParameters.egyptian(),
  };
}
