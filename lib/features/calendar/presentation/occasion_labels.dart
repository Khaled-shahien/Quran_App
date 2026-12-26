import '../../../core/utils/hijri_calendar_data.dart';
import '../../../l10n/localization.dart';

/// Names of the occasions in the language of the app. The bundled file holds
/// the Arabic ones; one that is not listed here keeps its own.
String occasionName(IslamicOccasion o) =>
    _arabic ? o.name : _namesEn[o.id] ?? o.name;

String? occasionNote(IslamicOccasion o) =>
    _arabic ? o.note : _notesEn[o.id] ?? o.note;

bool get _arabic => AppLanguage.code == 'ar';

const Map<String, String> _namesEn = {
  'hijri_new_year': 'Hijri New Year',
  'tasua_ashura': "Tasu'a and Ashura",
  'ramadan': 'Month of Ramadan',
  'last_ten_nights': 'Last ten nights of Ramadan',
  'eid_al_fitr': 'Eid al-Fitr',
  'first_ten_dhul_hijjah': 'First ten days of Dhu al-Hijjah',
  'tarwiyah': 'Day of Tarwiyah',
  'arafah': 'Day of Arafah',
  'eid_al_adha': 'Eid al-Adha',
  'tashreeq': 'Days of Tashreeq',
  'white_days': 'White days',
};

const Map<String, String> _notesEn = {
  'tasua_ashura': 'Fasting the ninth and tenth of Muharram is recommended',
  'arafah': 'Fasting it is recommended for those who are not on Hajj',
  'white_days':
      'Fasting the thirteenth, fourteenth and fifteenth is recommended',
};
