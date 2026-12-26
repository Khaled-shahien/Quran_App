import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/accessibility/digit_style.dart';
import '../../../../core/utils/dual_date.dart';
import '../../../../l10n/localization.dart';
import '../../domain/entities/adhan_settings.dart';
import '../../domain/entities/prayer_times_entity.dart';
import '../../domain/prayer_calculation_policy.dart';
import '../../domain/prayer_time_adjustments.dart';
import '../../domain/prayer_time_zone.dart';
import '../../domain/repositories/prayer_times_repository.dart';
import '../../presentation/prayer_labels.dart';
import 'local_prayer_notification_scheduler.dart';

/// One day on the widget: its Hijri date and its five prayers.
typedef PrayerWidgetDay = ({
  String? hijri,
  List<({DailyPrayer prayer, String name, DateTime at, String label})> prayers,
});

/// What the Android home-screen widget shows, written by the app.
///
/// Stored in the app's own SharedPreferences (key [key]), which the native
/// widget reads directly: the prayers of the next [days] days with their
/// instants and display times, each day's Hijri date, and the place. The
/// widget picks the day and the next prayer from the clock itself, so it
/// stays right between updates, also when the app is not opened for days.
/// Nothing is sent anywhere.
abstract final class PrayerWidgetData {
  static const String key = 'prayer_widget_v1';
  static const MethodChannel _channel = MethodChannel('sakina/widget');

  /// The background job writes them again twice a day. A phone that stops
  /// background work still has a right widget for two weeks.
  static const int days = 14;

  static int _lastRun = 0;

  static Map<String, Object?> encode({
    required String place,
    required List<PrayerWidgetDay> days,
  }) => {
    'version': 2,
    'place': place,
    'days': [
      for (final day in days)
        {
          'hijri': ?day.hijri,
          'prayers': [
            for (final p in day.prayers)
              {
                'id': p.prayer.name,
                'name': p.name,
                'at': p.at.millisecondsSinceEpoch,
                'label': p.label,
              },
          ],
        },
    ],
  };

  /// Calculates the coming days from the saved place and settings, saves
  /// them and asks the widget to redraw. Also runs in the background, where
  /// the redraw request is skipped. Never throws: the widget keeps what it
  /// had.
  static Future<void> update({
    required SharedPreferences prefs,
    required PrayerTimesRepository repository,
    DateTime Function() now = DateTime.now,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final int run = ++_lastRun;
    try {
      final Object? latitude = prefs.get('prayer_latitude');
      final Object? longitude = prefs.get('prayer_longitude');
      if (latitude is! double || longitude is! double) return;
      final String? zone = prefs.getString(prayerTimeZonePreferenceKey);
      final DigitStyle digits = digitStyleFromName(
        prefs.get(digitStylePreferenceKey),
      );
      final int hijriOffset = prefs.getInt('hijri_offset_days') ?? 0;
      final DateTime today = prayerWallTime(now(), zone);
      final coming = <PrayerWidgetDay>[];
      for (var offset = 0; offset < days; offset++) {
        final date = DateTime(today.year, today.month, today.day + offset);
        final PrayerTimesEntity? times = (await repository.getPrayerTimes(
          date,
          latitude,
          longitude,
          calculationMethod:
              prefs.getInt('prayer_method') ??
              PrayerCalculationPolicy.defaultMethod,
          madhab: AsrMadhab.fromStorage(prefs.get(AsrMadhab.preferenceKey)),
          timeZone: zone,
          adjustments: PrayerTimeAdjustments.read(prefs),
        )).valueOrNull;
        if (times == null) continue;
        final schedule = LocalPrayerNotificationScheduler.buildPrayerSchedule(
          prayerTimes: times,
          date: date,
        );
        if (schedule.length != 5) continue;
        final labels = {
          DailyPrayer.fajr: times.fajr,
          DailyPrayer.dhuhr: times.dhuhr,
          DailyPrayer.asr: times.asr,
          DailyPrayer.maghrib: times.maghrib,
          DailyPrayer.isha: times.isha,
        };
        final String? hijri = DualDate.of(
          date,
          hijriOffsetDays: hijriOffset,
        ).hijri;
        coming.add((
          hijri: hijri == null ? null : applyDigitStyle(hijri, digits),
          prayers: [
            for (final DailyPrayer p in DailyPrayer.values)
              (
                prayer: p,
                name: appL10n.prayerName(p),
                at: schedule[p]!,
                label: applyDigitStyle(_clock12(labels[p] ?? ''), digits),
              ),
          ],
        ));
      }
      // A newer place or setting is being written: do not put the old one back.
      if (coming.isEmpty || run != _lastRun) return;
      final Object? place = prefs.get('prayer_location_label');
      await prefs.setString(
        key,
        jsonEncode(
          encode(
            place: place is String
                ? place
                : appL10n.prayerTimesProviderMessage5,
            days: coming,
          ),
        ),
      );
      await refresh();
    } catch (error) {
      debugPrint('Prayer widget data not written: $error');
    }
  }

  /// `18:05` as `6:05`: beside the prayer's name morning or evening is clear,
  /// and the cells are narrow.
  static String _clock12(String time) {
    final List<String> parts = time.split(':');
    final int? hour = int.tryParse(parts.first);
    if (hour == null || parts.length != 2) return time;
    return '${hour % 12 == 0 ? 12 : hour % 12}:${parts.last}';
  }

  static Future<void> refresh() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('update');
    } on MissingPluginException {
      // Background isolate: the widget updates on its own schedule.
    } on PlatformException {
      // No widget placed, or the launcher refused; nothing to do.
    }
  }
}
