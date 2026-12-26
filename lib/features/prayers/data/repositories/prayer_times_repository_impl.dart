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

typedef _DayTimes = ({
  DateTime fajr,
  DateTime sunrise,
  DateTime dhuhr,
  DateTime asr,
  DateTime maghrib,
  DateTime isha,
});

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
    final bool nearThePole = latitude.abs() >= _nearThePole;
    final coordinates = adhan.Coordinates(
      nearThePole ? _twilightLatitude(latitude, date, longitude) : latitude,
      longitude,
    );
    final params = parametersFor(
      calculationMethod,
      date: date,
      madhab: madhab,
      coordinates: coordinates,
      adjustments: adjustments,
    );

    final adhan.PrayerTimes standard = adhan.PrayerTimes(
      // adhan_dart only reads the calendar day; times come back in UTC.
      date: DateTime.utc(date.year, date.month, date.day),
      coordinates: coordinates,
      calculationParameters: params,
    );
    final _DayTimes times = nearThePole
        ? _nearThePoleTimes(
            standard,
            params,
            latitudeWithSunrise(latitude, date, longitude: longitude),
            madhab,
          )
        : (
            fajr: standard.fajr,
            sunrise: standard.sunrise,
            dhuhr: standard.dhuhr,
            asr: standard.asr,
            maghrib: standard.maghrib,
            isha: standard.isha,
          );

    String wall(DateTime utc) {
      // To the nearest minute.
      final local = tz.TZDateTime.from(
        utc.add(const Duration(seconds: 30)),
        location,
      );
      return '${local.hour.toString().padLeft(2, '0')}:'
          '${local.minute.toString().padLeft(2, '0')}';
    }

    return PrayerTimesEntity(
      fetchedAt: fetchedAt,
      fajr: wall(times.fajr),
      sunrise: wall(times.sunrise),
      dhuhr: wall(times.dhuhr),
      asr: wall(times.asr),
      maghrib: wall(times.maghrib),
      isha: wall(times.isha),
      latitude: latitude,
      longitude: longitude,
      timezone: location.name,
      calculationMethod: calculationMethod,
    );
  }

  /// [latitude], or on the days when the sun does not rise or does not set
  /// there (Murmansk, Tromsø) the nearest latitude with at least an hour of
  /// day and an hour of night: without them there is no Maghrib.
  static double latitudeWithSunrise(
    double latitude,
    DateTime date, {
    double longitude = 0,
  }) {
    if (latitude.abs() < _nearThePole) return latitude;
    final DateTime noon = _roughNoon(date, longitude);
    if (_hoursToHorizon(latitude, noon, before: true) != null &&
        _hoursToHorizon(latitude, noon, before: false) != null) {
      return latitude;
    }
    return _latitudeWithin(latitude, noon, night: _anHour, day: _anHour);
  }

  /// Where adhan_dart is asked for the twilight. In summer it needs a night
  /// long enough to divide, on the days around as well; in winter only a sun
  /// that comes up at all.
  static double _twilightLatitude(
    double latitude,
    DateTime date,
    double longitude,
  ) {
    double usable = latitude;
    for (var day = -1; day <= 1; day++) {
      usable = _latitudeWithin(
        usable,
        _roughNoon(DateTime(date.year, date.month, date.day + day), longitude),
        night: _anHour,
        day: 0.9995,
      );
    }
    return usable;
  }

  static const double _radians = math.pi / 180;
  static const double _nearThePole = 65;

  /// The cosine of half an hour before or after the sun's lowest or highest
  /// point.
  static const double _anHour = 0.9914;

  /// The sun's centre at sunrise and sunset, in degrees.
  static const double _horizon = -50 / 60;

  static DateTime _roughNoon(DateTime date, double longitude) => DateTime.utc(
    date.year,
    date.month,
    date.day,
    12,
  ).subtract(Duration(seconds: (longitude * 240).round()));

  /// The cosine of the angle between noon and the sun reaching [altitude]
  /// degrees; beyond 1 it never sinks (or rises) that far.
  static double _cosHourAngle(
    double altitude,
    double latitude,
    double declination,
  ) {
    final double phi = latitude * _radians;
    final double delta = declination * _radians;
    return (math.sin(altitude * _radians) - math.sin(phi) * math.sin(delta)) /
        (math.cos(phi) * math.cos(delta));
  }

  /// The nearest latitude towards the equator where the cosine of the
  /// sunset's hour angle stays below [day] and above minus [night].
  static double _latitudeWithin(
    double latitude,
    DateTime noon, {
    required double night,
    required double day,
  }) {
    final double declination = _solarDeclination(noon);
    bool usable(double degrees) {
      final double cosine = _cosHourAngle(_horizon, degrees, declination);
      return cosine <= day && cosine >= -night;
    }

    if (usable(latitude)) return latitude;
    double near = 50 * latitude.sign;
    double far = latitude;
    for (var i = 0; i < 30; i++) {
      final double middle = (near + far) / 2;
      usable(middle) ? near = middle : far = middle;
    }
    return near;
  }

  /// The hours between [noon] and sunrise ([before]) or sunset, solved for
  /// the sun's position at that very moment. Where the sun does not cross
  /// the horizon: null, or half an hour from its lowest or highest point
  /// when [always] a time is needed.
  static double? _hoursToHorizon(
    double latitude,
    DateTime noon, {
    required bool before,
    bool always = false,
  }) {
    double hours = 6;
    for (var i = 0; i < 12; i++) {
      double cosine = _cosHourAngle(
        _horizon,
        latitude,
        _solarDeclination(_after(noon, before ? -hours : hours)),
      );
      if (cosine.abs() >= 1) {
        if (!always) return null;
        cosine = _anHour * cosine.sign;
      }
      hours = math.acos(cosine) / _radians / 15;
    }
    return hours;
  }

  static DateTime _after(DateTime time, double hours) =>
      time.add(Duration(seconds: (hours * 3600).round()));

  /// The day above 65 degrees. adhan_dart corrects its first estimate of
  /// each time only once, which there can leave sunset more than an hour
  /// off, before or after the real one. The sun's own times are solved here
  /// at [latitude]; the twilight comes from [standard].
  static _DayTimes _nearThePoleTimes(
    adhan.PrayerTimes standard,
    adhan.CalculationParameters params,
    double latitude,
    AsrMadhab madhab,
  ) {
    // The minutes added to a time by the method and by the user.
    Duration shift(adhan.Prayer prayer) => Duration(
      minutes:
          (params.adjustments[prayer] ?? 0) +
          (params.methodAdjustments[prayer] ?? 0),
    );
    final DateTime noon = standard.dhuhr.subtract(shift(adhan.Prayer.dhuhr));
    // A day can have a sunset but, by hours, no sunrise.
    final double morning = _hoursToHorizon(
      latitude,
      noon,
      before: true,
      always: true,
    )!;
    final double evening = _hoursToHorizon(
      latitude,
      noon,
      before: false,
      always: true,
    )!;
    final DateTime sunrise = _after(noon, -morning);
    final DateTime sunset = _after(noon, evening);

    DateTime dawn = standard.fajr.subtract(shift(adhan.Prayer.fajr));
    DateTime nightfall = standard.isha.subtract(shift(adhan.Prayer.isha));
    final int interval = params.ishaInterval ?? 0;
    if (morning + evening > 12) {
      // A short night is divided, not measured by the sun's depth: the same
      // share of the night that is really there.
      final DateTime rise = standard.sunrise.subtract(
        shift(adhan.Prayer.sunrise),
      );
      final DateTime set = standard.maghrib.subtract(
        shift(adhan.Prayer.maghrib),
      );
      const double day = 24 * 3600;
      final double share =
          (day - sunset.difference(sunrise).inSeconds) /
          (day - set.difference(rise).inSeconds);
      dawn = sunrise.subtract(rise.difference(dawn) * share);
      nightfall = sunset.add(nightfall.difference(set) * share);
    }
    if (interval > 0) nightfall = sunset.add(Duration(minutes: interval));

    return (
      fajr: dawn.add(shift(adhan.Prayer.fajr)),
      sunrise: sunrise.add(shift(adhan.Prayer.sunrise)),
      dhuhr: standard.dhuhr,
      asr: _asrNearThePole(noon, latitude, madhab).add(shift(adhan.Prayer.asr)),
      maghrib: sunset.add(shift(adhan.Prayer.maghrib)),
      isha: nightfall.add(shift(adhan.Prayer.isha)),
    );
  }

  /// The sun's declination in degrees, to about a hundredth of a degree
  /// (low-precision formula of the Astronomical Almanac).
  static double _solarDeclination(DateTime day) {
    final double n =
        day.difference(DateTime.utc(2000, 1, 1, 12)).inMinutes / 1440;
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

  /// Asr, solved for the hour angle directly. [noon] is the sun's transit.
  ///
  /// The lower the sun stands at noon, the sooner a shadow grows by the
  /// object's length. Where it only grazes the horizon there is no shadow to
  /// measure, and Asr stays as far from noon as on the last day with one.
  static DateTime _asrNearThePole(
    DateTime noon,
    double latitude,
    AsrMadhab madhab,
  ) {
    final int shadow = madhab == AsrMadhab.hanafi ? 2 : 1;
    final double declination = _solarDeclination(noon);
    final double zenith = math.min((latitude - declination).abs(), 89.5);
    final double altitude =
        math.atan(1 / (shadow + math.tan(zenith * _radians))) / _radians;
    final double cosine = _cosHourAngle(
      altitude,
      declination + zenith * latitude.sign,
      declination,
    );
    return _after(noon, math.acos(cosine.clamp(-1.0, 1.0)) / _radians / 15);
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
