import 'package:sakina_app/l10n/app_localizations.dart';

import '../domain/models/khatma_model.dart';

extension KhatmaLabels on AppLocalizations {
  /// [count] units of the plan, in words: "3 pages".
  String khatmaAmount(KhatmaTrackingUnit unit, int count) => switch (unit) {
    KhatmaTrackingUnit.page => khatmaPages(count),
    KhatmaTrackingUnit.hizb => khatmaHizbs(count),
    KhatmaTrackingUnit.juz => khatmaJuzs(count),
  };

  /// Where a khatma started. Not taken from the plan itself, which keeps the
  /// words of the language it was made in.
  String khatmaStart(int juz) => juz <= 1
      ? appRouterMessage4
      : khatmaLocationScreenMessage5(juz.toString());
}
