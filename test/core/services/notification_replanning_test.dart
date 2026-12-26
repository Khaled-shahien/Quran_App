import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/core/services/anchored_reminders.dart';
import 'package:sakina_app/core/services/daily_reminder_notifications.dart';
import 'package:sakina_app/core/services/notification_service.dart';
import 'package:sakina_app/features/prayers/domain/after_adhan.dart';
import 'package:sakina_app/features/prayers/domain/entities/adhan_settings.dart';
import 'package:sakina_app/features/prayers/domain/prayer_notification_ids.dart';
import 'package:sakina_app/features/prayers/domain/services/prayer_alert_planner.dart';
import 'package:sakina_app/l10n/localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_android_notifications.dart';

/// What reaches Android when alerts are planned again, as happens on every
/// opening of the app and twice a day in the background.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = NotificationService();
  late FakeAndroidNotifications android;
  late SharedPreferences prefs;

  final DateTime now = DateTime.now();
  DateTime tomorrowAt(int hour, [int minute = 0]) =>
      DateTime(now.year, now.month, now.day + 1, hour, minute);
  final times = <DailyPrayer, DateTime>{
    DailyPrayer.fajr: tomorrowAt(4, 50),
    DailyPrayer.dhuhr: tomorrowAt(11, 40),
    DailyPrayer.asr: tomorrowAt(14, 35),
    DailyPrayer.maghrib: tomorrowAt(16, 58),
    DailyPrayer.isha: tomorrowAt(18, 18),
  };
  int alertId(DailyPrayer prayer) =>
      prayerNotificationId(prayerBaseId(prayer), times[DailyPrayer.dhuhr]!);

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'prayer_latitude': 30.0444,
      'prayer_longitude': 31.2357,
    });
    prefs = await SharedPreferences.getInstance();
    android = FakeAndroidNotifications();
    await service.initialize();
    service.reminders.invalidate();
  });

  Future<void> plan({bool muted = false}) =>
      service.prayers.scheduleAllPrayersForDate(
        prayerTimes: times,
        settings: const AdhanSettings().copyWith(muted: muted),
        sunrise: tomorrowAt(6, 15),
      );

  group('prayer alerts', () {
    test('one already on screen is left alone', () async {
      await plan();
      final dhuhr = alertId(DailyPrayer.dhuhr);
      expect(android.pending.keys, contains(dhuhr));
      android.pending.remove(dhuhr); // shown
      android.cancelled.clear();
      await plan();
      expect(android.cancelled, isNot(contains(dhuhr)));
    });

    test('muting takes away the alerts and keeps the adhkar', () async {
      await prefs.setBool(AnchoredReminders.morningEnabledKey, true);
      await AnchoredReminders.setMorning(prefs, 20);
      await plan();
      final adhkar = AnchoredReminders.morningId(times[DailyPrayer.fajr]!);
      expect(
        android.pending.keys,
        containsAll([for (final p in DailyPrayer.values) alertId(p), adhkar]),
      );
      await plan(muted: true);
      expect(android.pending.keys, [adhkar]);
    });
  });

  group('Fajr alarm', () {
    setUp(
      () => AfterAdhanSettingsStore(
        prefs,
      ).write(const AfterAdhanSettings(fajrWake: true)),
    );

    test('rings instead of the Fajr alert, also when muted', () async {
      for (final muted in [false, true]) {
        await plan(muted: muted);
        expect(android.fajrWakes, hasLength(1));
        expect(
          android.pending.keys,
          isNot(contains(alertId(DailyPrayer.fajr))),
        );
      }
    });

    test('that may not ring leaves the ordinary Fajr alert', () async {
      android.exactAllowed = false;
      await plan();
      expect(android.fajrWakes, isEmpty);
      expect(android.pending.keys, contains(alertId(DailyPrayer.fajr)));

      // Also where Fajr itself is silent: the alarm was asked for.
      await plan(muted: true);
      expect(android.fajrWakes, isEmpty);
      expect(android.pending.keys, [alertId(DailyPrayer.fajr)]);
      await service.prayers.scheduleAllPrayersForDate(
        prayerTimes: times,
        settings: const AdhanSettings(
          modes: {DailyPrayer.fajr: PrayerAlertMode.silent},
        ),
        sunrise: tomorrowAt(6, 15),
      );
      expect(android.pending.keys, contains(alertId(DailyPrayer.fajr)));

      android
        ..exactAllowed = true
        ..enabled = false;
      await plan();
      expect(android.fajrWakes, isEmpty);
    });
  });

  group('daily reminders', () {
    Future<void> update({bool mulk = false}) =>
        service.reminders.updateAllAlarms(
          isMorningEnabled: true,
          isEveningEnabled: false,
          isMulkEnabled: mulk,
          isBaqarahEnabled: false,
          isDailyVerseEnabled: false,
        );
    final morning = DailyReminderNotifications.clockReminderId(morning: true);

    test('a change to one does not take another off the screen', () async {
      await update();
      expect(android.pending.keys, contains(morning));
      android.cancelled.clear();
      await update(mulk: true);
      expect(android.cancelled, isNot(contains(morning)));
      expect(android.pending, hasLength(2));
    });

    test('a new language rewrites the waiting ones', () async {
      addTearDown(() => AppLanguage.set('ar'));
      await update();
      final arabic = android.pending[morning]!['title'];
      AppLanguage.set('en');
      await update();
      expect(android.pending[morning]!['title'], isNot(arabic));
    });

    test('a new time from a restored backup is used', () async {
      await update();
      final before = android.pending[morning]!['scheduledDateTime'];
      await prefs.setInt('morning_alarm_hour', 9);
      await prefs.setInt('morning_alarm_minute', 41);
      await update();
      expect(android.pending[morning]!['scheduledDateTime'], isNot(before));
    });

    test('one tied to Fajr rings at its clock time without a place', () async {
      await AnchoredReminders.setMorning(prefs, 20);
      await prefs.setBool(AnchoredReminders.morningEnabledKey, true);
      await prefs.remove('prayer_latitude');
      await update();
      expect(android.pending.keys, contains(morning));

      // Once there is a place, only the one after Fajr is left.
      await prefs.setDouble('prayer_latitude', 30.0444);
      await plan();
      expect(android.pending.keys, isNot(contains(morning)));
      expect(
        android.pending.keys,
        contains(AnchoredReminders.morningId(times[DailyPrayer.fajr]!)),
      );
    });

    test('a new clock time does not add a second one beside Fajr', () async {
      await AnchoredReminders.setMorning(prefs, 20);
      await service.reminders.rescheduleSingleAlarm(
        type: 'morning',
        enabled: true,
      );
      expect(android.pending.keys, isNot(contains(morning)));
    });
  });
}
