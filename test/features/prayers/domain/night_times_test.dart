import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/features/prayers/domain/night_times.dart';

void main() {
  test('half and two thirds of the way from Maghrib to Fajr', () {
    final night = nightTimes(
      maghrib: DateTime(2026, 11, 18, 17),
      fajr: DateTime(2026, 11, 19, 5),
    );
    expect(night.middle, DateTime(2026, 11, 18, 23));
    expect(night.lastThird, DateTime(2026, 11, 19, 1));
  });

  test('are rounded to the minute', () {
    final night = nightTimes(
      maghrib: DateTime(2026, 11, 18, 16, 58),
      fajr: DateTime(2026, 11, 19, 4, 51),
    );
    // 713 minutes: 356.5 and 475.3.
    expect(night.middle, DateTime(2026, 11, 18, 22, 55));
    expect(night.lastThird, DateTime(2026, 11, 19, 0, 53));
  });
}
