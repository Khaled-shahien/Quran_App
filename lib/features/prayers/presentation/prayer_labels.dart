import 'package:sakina_app/l10n/app_localizations.dart';

import '../domain/country_names_en.dart';
import '../domain/entities/adhan_settings.dart';
import '../domain/prayer_city.dart';

/// Display names for prayers and alert modes. Logic keys on [DailyPrayer];
/// these strings are only shown, never compared.
extension AdhanLabels on AppLocalizations {
  String prayerName(DailyPrayer p) => switch (p) {
    DailyPrayer.fajr => prayerTimesWidgetMessage8,
    DailyPrayer.dhuhr => prayerTimesWidgetMessage9,
    DailyPrayer.asr => prayerTimesWidgetMessage10,
    DailyPrayer.maghrib => prayerTimesWidgetMessage11,
    DailyPrayer.isha => prayerTimesWidgetMessage12,
  };

  /// `05:12 PM`, as every prayer time is shown.
  String prayerClock(DateTime time) {
    final int hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    return '${hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')} '
        '${time.hour >= 12 ? alarmMenuItemMessage2 : alarmMenuItemMessage3}';
  }

  String alertMode(PrayerAlertMode m) => switch (m) {
    PrayerAlertMode.adhan => prayerAlertModeAdhan,
    PrayerAlertMode.sound => prayerAlertModeSound,
    PrayerAlertMode.notificationOnly => prayerAlertModeNotification,
    PrayerAlertMode.silent => prayerAlertModeSilent,
  };
}

/// Names of a listed place in the language of [l10n].
extension PrayerCityLabels on PrayerCity {
  String nameIn(AppLocalizations l10n) =>
      l10n.localeName == 'ar' ? name : englishName;

  String countryIn(AppLocalizations l10n) => l10n.localeName == 'ar'
      ? country
      : countryNamesEn[countryCode] ?? country;

  /// "Cairo, Egypt".
  String labelIn(AppLocalizations l10n) =>
      l10n.prayerLocationDialogMessage2(nameIn(l10n), countryIn(l10n));
}
