/// The adhkar categories. The content names them in Arabic, which stays the
/// key whatever language the interface uses.
enum AzkarCategory {
  morning('أذكار الصباح'),
  evening('أذكار المساء'),
  sleep('أذكار النوم'),
  afterPrayer('بعد الصلاة'),
  waking('الاستيقاظ'),
  mosque('أذكار المسجد'),
  sunnahDuas('أدعية مأثورة'),
  quranicDuas('أدعية قرآنية'),
  travel('دعاء السفر'),
  ruqyah('الرقية الشرعية');

  const AzkarCategory(this.key);

  /// The category's name in `assets/prayers_data.json`.
  final String key;
}
