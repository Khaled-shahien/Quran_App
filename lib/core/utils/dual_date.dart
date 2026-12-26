import 'package:hijri/hijri_calendar.dart';
import 'package:sakina_app/l10n/localization.dart';

/// Hijri (Umm al-Qura) and Gregorian representations of one civil day, in
/// the language of the app.
///
/// Month and weekday names are kept here rather than read from
/// [HijriCalendar.language], which is mutable global state.
class DualDate {
  const DualDate({
    required this.weekday,
    required this.gregorian,
    required this.hijri,
  });

  /// e.g. `الخميس`, or `Thursday`
  final String weekday;

  /// e.g. `5 نوفمبر 2026م`, or `5 November 2026`
  final String gregorian;

  /// e.g. `25 جمادى الأولى 1448هـ` or `25 Jumada al-Ula 1448 AH`, or null when the date is outside the
  /// Umm al-Qura table (1356–1500 AH).
  final String? hijri;

  /// [hijriOffsetDays] lets a later setting shift the Hijri date to match a
  /// local moon sighting.
  factory DualDate.of(DateTime date, {int hijriOffsetDays = 0}) {
    final DateTime day = DateTime(date.year, date.month, date.day);
    return DualDate(
      weekday: (_arabic ? _weekdays : _weekdaysEn)[day.weekday - 1],
      gregorian: _arabic
          ? '${day.day} ${_gregorianMonths[day.month - 1]} ${day.year}م'
          : '${day.day} ${_gregorianMonthsEn[day.month - 1]} ${day.year}',
      hijri: _hijri(day.add(Duration(days: hijriOffsetDays))),
    );
  }

  static String? _hijri(DateTime day) {
    try {
      final HijriCalendar h = HijriCalendar.fromDate(day);
      if (h.hMonth < 1 || h.hMonth > 12) return null;
      return '${h.hDay} ${hijriMonthNames[h.hMonth - 1]} '
          '${h.hYear}${_arabic ? 'هـ' : ' AH'}';
    } on ArgumentError {
      return null;
    }
  }
}

bool get _arabic => AppLanguage.code == 'ar';

const List<String> _weekdays = <String>[
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

const List<String> _weekdaysEn = <String>[
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const List<String> _gregorianMonths = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

const List<String> _gregorianMonthsEn = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Umm al-Qura month names, Muharram first.
List<String> get hijriMonthNames => _arabic ? _hijriMonths : _hijriMonthsEn;

/// The shortest name of a [DateTime.weekday].
String weekdayInitial(int weekday) => _arabic
    ? const ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'][weekday - 1]
    : const ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'][weekday - 1];

/// The week as Arab calendars show it, from Saturday.
const List<int> weekFromSaturday = <int>[
  DateTime.saturday,
  DateTime.sunday,
  DateTime.monday,
  DateTime.tuesday,
  DateTime.wednesday,
  DateTime.thursday,
  DateTime.friday,
];

const List<String> _hijriMonths = <String>[
  'محرم',
  'صفر',
  'ربيع الأول',
  'ربيع الآخر',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوال',
  'ذو القعدة',
  'ذو الحجة',
];

const List<String> _hijriMonthsEn = <String>[
  'Muharram',
  'Safar',
  'Rabi al-Awwal',
  'Rabi al-Thani',
  'Jumada al-Ula',
  'Jumada al-Akhirah',
  'Rajab',
  'Shaban',
  'Ramadan',
  'Shawwal',
  'Dhu al-Qadah',
  'Dhu al-Hijjah',
];
