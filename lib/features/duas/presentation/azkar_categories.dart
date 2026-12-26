import 'package:flutter/material.dart';
import 'package:sakina_app/l10n/app_localizations.dart';

import '../domain/azkar_category.dart';

/// How a category is shown.
extension AzkarCategoryLabels on AzkarCategory {
  IconData get icon => switch (this) {
    AzkarCategory.morning => Icons.wb_sunny_outlined,
    AzkarCategory.evening => Icons.nightlight_outlined,
    AzkarCategory.sleep => Icons.nights_stay_outlined,
    AzkarCategory.afterPrayer => Icons.accessibility_new_rounded,
    AzkarCategory.waking => Icons.wb_twilight_rounded,
    AzkarCategory.mosque => Icons.mosque_outlined,
    AzkarCategory.sunnahDuas => Icons.star_outline_rounded,
    AzkarCategory.quranicDuas => Icons.menu_book_outlined,
    AzkarCategory.travel => Icons.flight_takeoff_rounded,
    AzkarCategory.ruqyah => Icons.back_hand_outlined,
  };

  String title(AppLocalizations l10n) => switch (this) {
    AzkarCategory.morning => l10n.azkarScreenMessage1,
    AzkarCategory.evening => l10n.azkarScreenMessage2,
    AzkarCategory.sleep => l10n.azkarScreenMessage3,
    AzkarCategory.afterPrayer => l10n.azkarScreenMessage4,
    AzkarCategory.waking => l10n.azkarScreenMessage5,
    AzkarCategory.mosque => l10n.azkarScreenMessage6,
    AzkarCategory.sunnahDuas => l10n.azkarScreenMessage7,
    AzkarCategory.quranicDuas => l10n.azkarScreenMessage8,
    AzkarCategory.travel => l10n.azkarScreenMessage9,
    AzkarCategory.ruqyah => l10n.azkarScreenMessage10,
  };
}

/// What to call the category named [key] in the interface language.
String azkarCategoryTitle(AppLocalizations l10n, String key) =>
    AzkarCategory.values.where((c) => c.key == key).firstOrNull?.title(l10n) ??
    key;
