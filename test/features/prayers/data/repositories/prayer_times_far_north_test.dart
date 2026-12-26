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
        ('Reykjavik', 64.15, -21.94, 'Atlantic/Reykjavik', 3),
        ('Cairo', 30.04, 31.23, 'Africa/Cairo', 5),
      ]) {
    test('$name: in order every day of the year, with no jumps', () {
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
          for (var k = 0; k < day.length; k++) {
            final change = (day[k] - previous[k]).abs();
            // Up to 20 minutes, or that much around an hour when the clocks
            // change.
            expect(
              change <= 20 || (change - 60).abs() <= 15,
              isTrue,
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
}
