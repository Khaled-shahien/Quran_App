import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/core/result/result.dart';
import 'package:sakina_app/features/prayers/data/services/prayer_widget_data.dart';
import 'package:sakina_app/features/prayers/domain/entities/adhan_settings.dart';
import 'package:sakina_app/features/prayers/domain/entities/prayer_times_entity.dart';
import 'package:sakina_app/features/prayers/domain/prayer_calculation_policy.dart';
import 'package:sakina_app/features/prayers/domain/prayer_time_adjustments.dart';
import 'package:sakina_app/features/prayers/domain/repositories/prayer_times_repository.dart';
import 'package:sakina_app/features/prayers/presentation/providers/prayer_times_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repository implements PrayerTimesRepository {
  @override
  Future<Result<PrayerTimesEntity>> getPrayerTimes(
    DateTime date,
    double latitude,
    double longitude, {
    int calculationMethod = PrayerCalculationPolicy.defaultMethod,
    AsrMadhab madhab = AsrMadhab.standard,
    String? timeZone,
    PrayerTimeAdjustments adjustments = PrayerTimeAdjustments.none,
  }) async => Success(
    PrayerTimesEntity(
      fajr: '04:50',
      sunrise: '06:15',
      dhuhr: '11:40',
      asr: '14:35',
      maghrib: '16:58',
      isha: '18:18',
      timezone: 'Africa/Cairo',
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('encode keeps order, instants and display labels', () {
    final data = PrayerWidgetData.encode(
      place: 'القاهرة، مصر',
      days: [
        (
          hijri: '٧ جمادى الآخرة ١٤٤٨هـ',
          prayers: [
            (
              prayer: DailyPrayer.fajr,
              name: 'الفجر',
              at: DateTime.utc(2026, 11, 18, 2, 50),
              label: '4:50',
            ),
          ],
        ),
      ],
    );
    final day = (data['days'] as List).single as Map;
    final p = (day['prayers'] as List).single as Map;
    expect(p['id'], 'fajr');
    expect(p['at'], DateTime.utc(2026, 11, 18, 2, 50).millisecondsSinceEpoch);
    expect(day['hijri'], isNotNull);
  });

  group('after a place is chosen', () {
    late SharedPreferences prefs;
    late PrayerTimesProvider provider;

    setUp(() async {
      SharedPreferences.setMockInitialValues({'digit_style': 'arabic'});
      prefs = await SharedPreferences.getInstance();
      provider = PrayerTimesProvider(
        repository: _Repository(),
        preferences: prefs,
        nearestCity: (_, _) async => null,
      );
      addTearDown(provider.dispose);
      await provider.selectLocation(
        30.0444,
        31.2357,
        'القاهرة',
        5,
        timeZone: 'Africa/Cairo',
      );
    });

    Map<String, dynamic> written() =>
        jsonDecode(prefs.getString(PrayerWidgetData.key)!)
            as Map<String, dynamic>;

    // It used to hold two days, so a widget went blank when the app was not
    // opened for longer.
    test('two weeks of days are written in order', () {
      final days = (written()['days'] as List).cast<Map<String, dynamic>>();
      expect(days, hasLength(PrayerWidgetData.days));
      expect(written()['place'], 'القاهرة');
      final prayers = [
        for (final day in days) ...(day['prayers'] as List).cast<Map>(),
      ];
      expect(prayers, hasLength(PrayerWidgetData.days * 5));
      expect(prayers.first['label'], '٤:٥٠');
      expect(prayers[1]['label'], '١١:٤٠');
      expect(prayers[2]['label'], '٢:٣٥');
      final ats = [for (final p in prayers) p['at'] as int];
      expect(ats, orderedEquals([...ats]..sort()));
    });

    test('each day has its own Hijri date', () {
      final days = (written()['days'] as List).cast<Map<String, dynamic>>();
      final dates = {for (final day in days) day['hijri']};
      expect(dates, hasLength(days.length));
      expect(dates.contains(null), isFalse);
    });

    test('a background run writes the same from the saved settings', () async {
      final before = written();
      await prefs.remove(PrayerWidgetData.key);
      await PrayerWidgetData.update(prefs: prefs, repository: _Repository());
      expect(written(), before);
    });

    test('without a place nothing is written', () async {
      await prefs.remove('prayer_latitude');
      await prefs.remove(PrayerWidgetData.key);
      await PrayerWidgetData.update(prefs: prefs, repository: _Repository());
      expect(prefs.containsKey(PrayerWidgetData.key), isFalse);
    });
  });
}
