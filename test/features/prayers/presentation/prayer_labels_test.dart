import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/features/prayers/presentation/prayer_labels.dart';
import 'package:sakina_app/l10n/app_localizations_ar.dart';
import 'package:sakina_app/l10n/app_localizations_en.dart';

void main() {
  test('the time left is counted the way it is spoken', () {
    final ar = AppLocalizationsAr();
    String left(int hours, int minutes) =>
        ar.durationLeft(Duration(hours: hours, minutes: minutes));
    expect(left(0, 0), '0 دقيقة');
    expect(left(0, 1), 'دقيقة');
    expect(left(0, 2), 'دقيقتين');
    expect(left(0, 3), '3 دقائق');
    expect(left(0, 10), '10 دقائق');
    expect(left(0, 11), '11 دقيقة');
    expect(left(1, 0), 'ساعة');
    expect(left(2, 9), 'ساعتين و9 دقائق');
    expect(left(5, 45), '5 ساعات و45 دقيقة');
    expect(left(11, 2), '11 ساعة ودقيقتين');
    expect(ar.durationLeft(const Duration(minutes: -3)), '0 دقيقة');

    final en = AppLocalizationsEn();
    expect(en.durationLeft(const Duration(hours: 2, minutes: 9)), '2 h 9 min');
    expect(en.prayerReminderMinutes(1), '1 minute before');
    expect(ar.prayerReminderMinutes(10), 'قبل 10 دقائق');
    expect(ar.anchoredAfterPrayer(5, 'الفجر'), 'بعد الفجر بـ5 دقائق');
  });
}
