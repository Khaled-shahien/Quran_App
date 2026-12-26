import 'package:sakina_app/features/prayers/domain/entities/adhan_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/features/prayers/data/services/local_prayer_notification_scheduler.dart';
import 'package:sakina_app/features/prayers/domain/entities/prayer_times_entity.dart';
import 'package:sakina_app/features/prayers/domain/prayer_notification_ids.dart';
import 'package:sakina_app/features/prayers/domain/services/prayer_alert_planner.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePrayerNotificationGateway implements PrayerNotificationGateway {
  int scheduleCalls = 0;
  int cancelCalls = 0;
  Map<DailyPrayer, DateTime>? scheduledPrayerTimes;
  AdhanSettings? scheduledSettings;

  @override
  Future<void> cancelAllPrayerNotifications() async {
    cancelCalls++;
  }

  @override
  Future<void> scheduleAllPrayersForDate({
    required Map<DailyPrayer, DateTime> prayerTimes,
    required AdhanSettings settings,
    DateTime? sunrise,
  }) async {
    scheduleCalls++;
    scheduledSettings = settings;
    scheduledPrayerTimes = Map<DailyPrayer, DateTime>.from(prayerTimes);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'schedules in the selected timezone rather than device timezone',
    () async {
      SharedPreferences.setMockInitialValues({});
      final gateway = FakePrayerNotificationGateway();
      final scheduler = LocalPrayerNotificationScheduler(
        prefs: await SharedPreferences.getInstance(),
        notificationGateway: gateway,
      );
      await scheduler.schedulePrayerNotifications(
        date: DateTime(2026, 1, 1),
        prayerTimes: PrayerTimesEntity(fajr: '05:00', timezone: 'Asia/Riyadh'),
      );
      expect(
        gateway.scheduledPrayerTimes![DailyPrayer.fajr]!.toUtc(),
        DateTime.utc(2026, 1, 1, 2),
      );
    },
  );

  test('schedules the five daily prayer notifications', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final gateway = FakePrayerNotificationGateway();
    final scheduler = LocalPrayerNotificationScheduler(
      prefs: prefs,
      notificationGateway: gateway,
    );

    await scheduler.schedulePrayerNotifications(
      date: DateTime(2026, 3, 23),
      prayerTimes: PrayerTimesEntity(
        fajr: '05:00 (EET)',
        sunrise: '06:20',
        dhuhr: '12:15',
        asr: '15:40',
        maghrib: '18:30',
        isha: '19:45',
      ),
    );

    expect(gateway.scheduleCalls, 1);
    expect(gateway.cancelCalls, 0);
    expect(gateway.scheduledPrayerTimes, isNotNull);
    expect(gateway.scheduledPrayerTimes!.keys, DailyPrayer.values);
    expect(
      gateway.scheduledPrayerTimes![DailyPrayer.fajr],
      DateTime(2026, 3, 23, 5),
    );
    expect(
      gateway.scheduledPrayerTimes![DailyPrayer.isha],
      DateTime(2026, 3, 23, 19, 45),
    );
  });

  // Switching prayer alerts off used to cancel the whole day, and with it
  // the adhkar reminders, wird parts and Fajr alarm, which have switches of
  // their own. The day is now planned with the alerts muted.
  test('plans the day muted when prayer alerts are switched off', () async {
    SharedPreferences.setMockInitialValues({
      LocalPrayerNotificationScheduler.prayerNotificationsEnabledPreferenceKey:
          false,
    });
    final prefs = await SharedPreferences.getInstance();
    final gateway = FakePrayerNotificationGateway();
    final scheduler = LocalPrayerNotificationScheduler(
      prefs: prefs,
      notificationGateway: gateway,
    );

    await scheduler.schedulePrayerNotifications(
      date: DateTime(2026, 3, 23),
      prayerTimes: PrayerTimesEntity(fajr: '05:00'),
    );

    expect(gateway.scheduleCalls, 1);
    expect(gateway.cancelCalls, 0);
    final settings = gateway.scheduledSettings!;
    expect(settings.hasReminder, isFalse);
    for (final prayer in DailyPrayer.values) {
      expect(settings.modeFor(prayer), PrayerAlertMode.silent);
      expect(settings.chosenModeFor(prayer), isNot(PrayerAlertMode.silent));
    }
  });

  group('buildPrayerSchedule', () {
    test('an Isha after midnight belongs to the next day', () {
      final schedule = LocalPrayerNotificationScheduler.buildPrayerSchedule(
        date: DateTime(2026, 6, 21),
        prayerTimes: PrayerTimesEntity(
          fajr: '02:50',
          dhuhr: '14:26',
          asr: '18:42',
          maghrib: '22:10',
          isha: '00:24',
          timezone: 'Europe/Madrid',
        ),
      );
      expect(
        schedule[DailyPrayer.maghrib]!.toUtc(),
        DateTime.utc(2026, 6, 21, 20, 10),
      );
      expect(
        schedule[DailyPrayer.isha]!.toUtc(),
        DateTime.utc(2026, 6, 21, 22, 24),
      );
      expect(schedule.values, orderedEquals([...schedule.values]..sort()));
    });

    // Vorkuta lies far east in Moscow's time zone: noon is at 11:45 and in
    // June dawn comes before midnight.
    test('a Fajr before midnight belongs to the day before', () {
      final schedule = LocalPrayerNotificationScheduler.buildPrayerSchedule(
        date: DateTime(2026, 6, 21),
        prayerTimes: PrayerTimesEntity(
          fajr: '23:52',
          sunrise: '00:15',
          dhuhr: '11:46',
          asr: '16:30',
          maghrib: '23:14',
          isha: '23:33',
          timezone: 'Europe/Moscow',
        ),
      );
      expect(
        schedule[DailyPrayer.fajr]!.toUtc(),
        DateTime.utc(2026, 6, 20, 20, 52),
      );
      expect(schedule.values, orderedEquals([...schedule.values]..sort()));
    });

    test('and keeps the notification slot of the day it closes', () {
      Map<DailyPrayer, DateTime> on(int day) =>
          LocalPrayerNotificationScheduler.buildPrayerSchedule(
            date: DateTime(2026, 6, day),
            prayerTimes: PrayerTimesEntity(
              fajr: '02:50',
              dhuhr: '14:26',
              asr: '18:42',
              maghrib: '22:10',
              isha: '00:24',
            ),
          );
      int id(int day) => prayerNotificationId(
        prayerBaseId(DailyPrayer.isha),
        prayerDayOf(on(day)),
      );
      expect(id(22), isNot(id(21)));
    });
  });
}
