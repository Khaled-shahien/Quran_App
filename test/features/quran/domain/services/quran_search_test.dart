import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/features/quran/data/data_sources/quran_master_asset.dart';
import 'package:sakina_app/features/quran/domain/entities/ayah_entity.dart';
import 'package:sakina_app/features/quran/domain/services/quran_search.dart';

void main() {
  final ayah = AyahEntity(
    number: 1,
    text: 'بِسْمِ ٱللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
    numberInSurah: 1,
    juz: 1,
    manzil: 1,
    page: 1,
    ruku: 1,
    hizbQuarter: 1,
    sajda: false,
  );
  test(
    'matches undiacritized Arabic while preserving text and exact location',
    () {
      final result = searchQuran({
        1: [ayah],
      }, 'الله الرحمن').single;
      expect(result.surahNumber, 1);
      expect(result.ayah, same(ayah));
      expect(
        normalizeArabicSearch(
          ayah.text.substring(result.start, result.end),
        ).trim(),
        'الله الرحمن',
      );
    },
  );
  test('empty, marks-only, and absent queries have no matches', () {
    for (final query in ['', '  ', 'َُ', 'غير موجود']) {
      expect(
        searchQuran({
          1: [ayah],
        }, query),
        isEmpty,
      );
    }
  });
  test('normalizes hamza, alif maqsura, and tatweel', () {
    expect(normalizeArabicSearch('إلى آيـات'), 'الي ايات');
  });

  group('index', () {
    AyahEntity a(int n, String text) => AyahEntity(
      number: n,
      text: text,
      numberInSurah: n,
      juz: 1,
      manzil: 1,
      page: 1,
      ruku: 1,
      hizbQuarter: 1,
      sajda: false,
    );

    test('whole-word matches come first, then word starts, then inside', () {
      final index = QuranSearchIndex({
        1: [a(1, 'فصبر صبر'), a(2, 'واصبر وما صبرك'), a(3, 'اصبر')],
        2: [a(1, 'صبر جميل')],
      });
      final results = index.search('صبر');
      expect(
        [for (final r in results) (r.surahNumber, r.ayah.numberInSurah)],
        [(1, 1), (2, 1), (1, 2), (1, 3)],
      );
    });

    test('highlights the original text of the best occurrence', () {
      final ayah = a(1, 'وَٱصْبِرْ وَمَا صَبْرُكَ');
      final result = QuranSearchIndex({
        1: [ayah],
      }).search('صبرك').single;
      expect(ayah.text.substring(result.start, result.end), 'صَبْرُكَ');
    });
  });

  group('the whole Quran', () {
    late Map<int, List<AyahEntity>> source;
    late QuranSearchIndex index;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final surahs = await QuranMasterAsset.load();
      source = {
        for (final s in surahs)
          s['number'] as int: [
            for (final ayah
                in (s['ayahs'] as List).cast<Map<String, dynamic>>())
              a0(ayah),
          ],
      };
      index = QuranSearchIndex(source);
    });

    test('has every ayah', () => expect(index.length, 6236));

    // The words as people type them; the mushaf spells each differently.
    for (final (query, surah, ayah) in [
      ('العالمين', 1, 2),
      ('مالك يوم الدين', 1, 4),
      ('الصراط المستقيم', 1, 6),
      ('ذلك الكتاب لا ريب فيه', 2, 2),
      ('الصلاة', 2, 3),
      ('الصلوة', 2, 3),
      ('الصلاه', 2, 3),
      ('الزكاة', 2, 43),
      ('الربا', 2, 275),
      ('الحياة الدنيا', 2, 85),
      ('إبراهيم', 2, 124),
      ('ابراهيم', 14, 35),
      ('إسرائيل', 2, 40),
      ('داوود', 2, 251),
      ('داود', 2, 251),
      ('يا أيها الذين آمنوا', 2, 104),
      ('ياأيها الناس', 2, 21),
      ('يا قوم', 2, 54),
      ('الإنسان', 103, 2),
      ('السماوات والأرض', 2, 33),
      ('الليل', 92, 1),
      ('الملائكة', 2, 31),
      ('للملائكة', 2, 30),
      ('القرآن', 2, 185),
      ('سبحان', 17, 1),
      ('الشيطان', 2, 36),
      ('هؤلاء', 2, 31),
      ('أولئك', 2, 5),
      ('يسألونك', 2, 189),
      ('شيئا', 2, 48),
      ('رؤوف', 2, 143),
      ('مسؤولا', 17, 34),
      ('آدم', 2, 31),
      ('هدانا', 7, 43),
      ('موسى', 2, 51),
      ('رحمة الله', 2, 218),
      ('النبيين', 2, 61),
      ('الرحمن', 55, 1),
      ('الله لا إله إلا هو', 2, 255),
      ('الأخرة', 2, 4),
      ('القرأن', 2, 185),
      ('السماء', 2, 19),
      ('العلماء', 35, 28),
      ('جزاء', 5, 33),
      ('خاطئين', 12, 97),
      ('مستهزئون', 2, 14),
      ('مائة', 2, 259),
      ('امرأة', 3, 35),
      ('جاءوا', 3, 184),
      ('سيئة', 2, 81),
    ]) {
      test('finds "$query" in $surah:$ayah', () {
        final hits = index.search(query);
        expect(
          hits.any(
            (r) => r.surahNumber == surah && r.ayah.numberInSurah == ayah,
          ),
          isTrue,
          reason: '${hits.length} ayahs found',
        );
      });
    }

    test('every ayah is found by its own words, typed plain or copied', () {
      for (final MapEntry(key: surah, value: ayahs) in source.entries) {
        for (final ayah in ayahs) {
          for (final query in [ayah.text, normalizeArabicSearch(ayah.text)]) {
            expect(
              SearchText(ayah.text).find(query)?.rank,
              QuranMatchRank.word,
              reason: '$surah:${ayah.numberInSurah} "$query"',
            );
          }
        }
      }
    });

    // A hamza that may be left out of the search turned ماء into ما, and the
    // few verses that have the word came after hundreds that do not.
    for (final (query, surah, ayah) in [
      ('ماء', 2, 22),
      ('مؤمن', 2, 221),
      ('لؤلؤ', 52, 24),
      ('بئر', 22, 45),
      ('ذئب', 12, 13),
    ]) {
      test('"$query" finds the word itself first', () {
        final hits = index.search(query).take(30).toList();
        final first = hits.first;
        expect(
          normalizeArabicSearch(
            first.ayah.text.substring(first.start, first.end),
          ).trim(),
          normalizeArabicSearch(query),
        );
        expect(
          hits.any(
            (r) => r.surahNumber == surah && r.ayah.numberInSurah == ayah,
          ),
          isTrue,
        );
      });
    }

    test('a written alif is still needed: كتاب is not كتب', () {
      final hits = index.search('كتاب');
      final kutiba = source[2]!.firstWhere((a) => a.numberInSurah == 183);
      expect(hits.map((r) => r.ayah), isNot(contains(kutiba)));
      expect(index.search('لا يوجد مثل هذه العبارة'), isEmpty);
    });

    test('a highlight covers whole letters with their marks', () {
      final mark = RegExp(r'^[\u064B-\u065F\u0670\u06D6-\u06ED]');
      for (final query in ['موسى', 'العالمين', 'الصلاة', 'آدم', 'الليل']) {
        for (final r in index.search(query)) {
          expect(mark.hasMatch(r.ayah.text.substring(r.start)), isFalse);
          expect(mark.hasMatch(r.ayah.text.substring(r.end)), isFalse);
        }
      }
    });

    test('a search over the whole Quran stays quick', () {
      final watch = Stopwatch()..start();
      for (final query in ['ا', 'الله', 'يا', 'العالمين', 'والذين آمنوا']) {
        index.search(query);
      }
      // About 40 ms each at worst on a slow machine; the limit is generous.
      expect(watch.elapsedMilliseconds, lessThan(2500));
    });
  });
}

AyahEntity a0(Map<String, dynamic> json) => AyahEntity(
  number: json['number'] as int,
  text: json['text'] as String,
  numberInSurah: json['numberInSurah'] as int,
  juz: 1,
  manzil: 1,
  page: json['page'] as int,
  ruku: 1,
  hizbQuarter: 1,
  sajda: false,
);
