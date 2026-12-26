import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/features/prayers/data/repositories/prayer_times_repository_impl.dart';
import 'package:sakina_app/features/prayers/domain/prayer_calculation_policy.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Where the sun does not rise or set on some days, the times used to come
/// out of order (Asr after Maghrib, Isha before it) for weeks, or to jump by
/// hours from one day to the next.
void main() {
  setUpAll(tzdata.initializeTimeZones);

  int minutes(String time) {
    final [hour, minute] = time.split(':').map(int.parse).toList();
    return hour * 60 + minute;
  }

  /// The day's six times as minutes around its own noon: a sunset or Isha
  /// that reads earlier than Dhuhr is after midnight, a Fajr or sunrise that
  /// reads later is before it.
  List<int> dayOf(DateTime date, double lat, double lon, String zone, int m) {
    final t = PrayerTimesRepositoryImpl.calculate(
      date: date,
      latitude: lat,
      longitude: lon,
      calculationMethod: m,
      madhab: AsrMadhab.standard,
      location: tz.getLocation(zone),
    );
    final noon = minutes(t.dhuhr!);
    int morning(String s) => minutes(s) > noon ? minutes(s) - 1440 : minutes(s);
    int evening(String s) => minutes(s) < noon ? minutes(s) + 1440 : minutes(s);
    return [
      morning(t.fajr!),
      morning(t.sunrise!),
      noon,
      evening(t.asr!),
      evening(t.maghrib!),
      evening(t.isha!),
    ];
  }

  for (final (String name, double lat, double lon, String zone, int method)
      in const [
        ('Murmansk', 68.97, 33.08, 'Europe/Moscow', 14),
        ('Norilsk', 69.35, 88.2, 'Asia/Krasnoyarsk', 14),
        ('Tromsø', 69.65, 18.96, 'Europe/Oslo', 3),
        ('Kiruna', 67.86, 20.22, 'Europe/Stockholm', 3),
        ('Rovaniemi', 66.5, 25.73, 'Europe/Helsinki', 3),
        ('Vorkuta', 67.5, 64.03, 'Europe/Moscow', 14),
        ('Longyearbyen', 78.22, 15.65, 'Arctic/Longyearbyen', 3),
        ('Reykjavik', 64.15, -21.94, 'Atlantic/Reykjavik', 3),
        ('Cairo', 30.04, 31.23, 'Africa/Cairo', 5),
      ]) {
    test('$name: in order every day of the year, with no jumps', () {
      final int limit = lat > 65 ? 35 : 20;
      List<int>? previous;
      for (var i = 0; i < 366; i++) {
        final date = DateTime(2026, 1, 1 + i);
        final day = dayOf(date, lat, lon, zone, method);
        expect(
          day,
          orderedEquals({...day}.toList()..sort()),
          reason: '$name on $date',
        );
        if (previous != null) {
          // An hour more or less when the clocks change.
          final int clocks = 60 * ((day[2] - previous[2]) / 60).round();
          for (var k = 0; k < day.length; k++) {
            final change = (day[k] - previous[k] - clocks).abs();
            // On the first days with a sunrise or a sunset the sun itself
            // moves by half an hour a day.
            expect(
              change,
              lessThanOrEqualTo(limit),
              reason: '$name on $date: time $k moved by $change minutes',
            );
          }
        }
        previous = day;
      }
    });
  }

  test('a place where the sun rises and sets keeps its own latitude', () {
    for (final latitude in const [30.04, 51.5, 60.15, 64.15, -34.6]) {
      for (var month = 1; month <= 12; month++) {
        expect(
          PrayerTimesRepositoryImpl.latitudeWithSunrise(
            latitude,
            DateTime(2026, month, 21),
          ),
          latitude,
        );
      }
    }
  });

  /// The altitude of the sun's centre in degrees, by the Astronomical
  /// Almanac's low-precision formulas: written apart from the app's own.
  double altitude(DateTime utc, double lat, double lon) {
    const double r = math.pi / 180;
    final n = utc.difference(DateTime.utc(2000, 1, 1, 12)).inSeconds / 86400;
    final l = 280.460 + 0.9856474 * n;
    final g = (357.528 + 0.9856003 * n) * r;
    final lambda = (l + 1.915 * math.sin(g) + 0.020 * math.sin(2 * g)) * r;
    final eps = (23.439 - 0.0000004 * n) * r;
    final ra = math.atan2(math.cos(eps) * math.sin(lambda), math.cos(lambda));
    final dec = math.asin(math.sin(eps) * math.sin(lambda));
    final sidereal = (280.46062 + 360.98564737 * n + lon) * r;
    return math.asin(
          math.sin(lat * r) * math.sin(dec) +
              math.cos(lat * r) * math.cos(dec) * math.cos(sidereal - ra),
        ) /
        r;
  }

  test('north of 65 degrees the sun is at the horizon at Maghrib', () {
    var checked = 0;
    for (final (double lat, double lon) in const [
      (68.97, 33.08),
      (67.86, 20.22),
      (66.5, 25.73),
      (65.5, -20.0),
      (69.35, 88.2),
    ]) {
      for (var i = 0; i < 365; i++) {
        final date = DateTime(2026, 1, 1 + i);
        final used = PrayerTimesRepositoryImpl.latitudeWithSunrise(
          lat,
          date,
          longitude: lon,
        );
        final t = PrayerTimesRepositoryImpl.calculate(
          date: date,
          latitude: lat,
          longitude: lon,
          // Muslim World League adds no minutes to sunrise or Maghrib.
          calculationMethod: 3,
          madhab: AsrMadhab.standard,
          location: tz.UTC,
        );
        final noon = minutes(t.dhuhr!);
        for (final (String time, bool evening) in [
          (t.sunrise!, false),
          (t.maghrib!, true),
        ]) {
          final int at = minutes(time);
          final int day = evening && at < noon
              ? 1
              : !evening && at > noon
              ? -1
              : 0;
          final utc = DateTime.utc(
            date.year,
            date.month,
            date.day + day,
            0,
            at,
          );
          expect(
            altitude(utc, used, lon),
            closeTo(-50 / 60, 0.1),
            reason: '$lat on $date, latitude $used, $time',
          );
          checked++;
        }
      }
    }
    expect(checked, 5 * 365 * 2);
  });

  test('a real sunrise and sunset are used on every day that has them', () {
    // Dates around the polar night and the midnight sun, where the sun does
    // rise and set (Kiruna's polar night is 10 December to 1 January,
    // Murmansk's midnight sun 21 May to 23 July).
    for (final (double lat, double lon, DateTime date) in [
      (67.86, 20.22, DateTime(2026, 1, 5)),
      (66.5, 25.73, DateTime(2026, 12, 21)),
      (68.97, 33.08, DateTime(2026, 11, 28)),
      (68.97, 33.08, DateTime(2026, 7, 26)),
    ]) {
      expect(
        PrayerTimesRepositoryImpl.latitudeWithSunrise(
          lat,
          date,
          longitude: lon,
        ),
        lat,
        reason: '$date',
      );
    }
    for (final date in [DateTime(2026, 6, 21), DateTime(2026, 12, 21)]) {
      expect(
        PrayerTimesRepositoryImpl.latitudeWithSunrise(68.97, date),
        lessThan(68.97),
      );
    }
  });
}
