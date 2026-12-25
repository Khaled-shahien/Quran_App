import 'package:flutter/material.dart';
import 'package:sakina_app/l10n/app_localizations.dart';

/// The adhkar categories. The content names them in Arabic, which stays the
/// key whatever language the interface uses.
enum AzkarCategory {
  morning('أذكار الصباح', Icons.wb_sunny_outlined),
  evening('أذكار المساء', Icons.nightlight_outlined),
  sleep('أذكار النوم', Icons.nights_stay_outlined),
  afterPrayer('بعد الصلاة', Icons.accessibility_new_rounded),
  waking('الاستيقاظ', Icons.wb_twilight_rounded),
  mosque('أذكار المسجد', Icons.mosque_outlined),
  sunnahDuas('أدعية مأثورة', Icons.star_outline_rounded),
  quranicDuas('أدعية قرآنية', Icons.menu_book_outlined),
  travel('دعاء السفر', Icons.flight_takeoff_rounded),
  ruqyah('الرقية الشرعية', Icons.back_hand_outlined);

  const AzkarCategory(this.key, this.icon);

  /// The category's name in `assets/prayers_data.json`.
  final String key;
  final IconData icon;

  String title(AppLocalizations l10n) => switch (this) {
    morning => l10n.azkarScreenMessage1,
    evening => l10n.azkarScreenMessage2,
    sleep => l10n.azkarScreenMessage3,
    afterPrayer => l10n.azkarScreenMessage4,
    waking => l10n.azkarScreenMessage5,
    mosque => l10n.azkarScreenMessage6,
    sunnahDuas => l10n.azkarScreenMessage7,
    quranicDuas => l10n.azkarScreenMessage8,
    travel => l10n.azkarScreenMessage9,
    ruqyah => l10n.azkarScreenMessage10,
  };

  /// What to call the category named [key] in the interface language.
  static String titleOf(AppLocalizations l10n, String key) =>
      values.where((c) => c.key == key).firstOrNull?.title(l10n) ?? key;
}
