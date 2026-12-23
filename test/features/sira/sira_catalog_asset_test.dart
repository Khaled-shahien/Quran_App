import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/features/sira/domain/entities/sira_entities.dart';
import 'package:sakina_app/features/sira/domain/services/sira_search.dart';

import 'sira_test_helpers.dart';

/// The bundled catalog against the spec and against the app's own Quran
/// and hadith assets: every copied text must match its source exactly.
void main() {
  late SiraCatalog catalog;
  late Map<int, Map<String, dynamic>> library;
  late Map<int, Map<int, String>> quran;

  setUpAll(() {
    catalog = realCatalog();
    final Map<String, dynamic> lib =
        jsonDecode(
              File('assets/hadeath/hadeethenc_library.json').readAsStringSync(),
            )
            as Map<String, dynamic>;
    library = <int, Map<String, dynamic>>{
      for (final dynamic item in lib['items'] as List<dynamic>)
        (item as Map<String, dynamic>)['id'] as int: item,
    };
    final List<dynamic> master =
        jsonDecode(File('assets/quran_master.json').readAsStringSync())
            as List<dynamic>;
    quran = <int, Map<int, String>>{
      for (final dynamic surah in master)
        (surah as Map)['number'] as int: <int, String>{
          for (final dynamic ayah in surah['ayahs'] as List<dynamic>)
            (ayah as Map)['numberInSurah'] as int: (ayah['text'] as String)
                .replaceAll('﻿', ''),
        },
    };
  });

  Iterable<HadithExcerpt> allHadith() => <HadithExcerpt>[
    for (final Battle b in catalog.battles) ...b.hadith,
    for (final Companion c in catalog.companions) ...c.hadith,
  ];

  Iterable<RefCite> allCites() sync* {
    Iterable<RefCite> of(Iterable<SiraParagraph> ps) =>
        ps.expand((p) => p.refs);
    for (final Battle b in catalog.battles) {
      yield* b.sources;
      yield* of(b.background);
      yield* of(b.outcome);
      yield* of(b.disputes);
      yield* of(b.events.map((e) => e.paragraph));
    }
    for (final Companion c in catalog.companions) {
      yield* c.sources;
      yield* of(<SiraParagraph>[?c.birth, ?c.death]);
      yield* of(c.disputes);
      yield* of(c.biography.expand((s) => s.paragraphs));
      yield* of(c.stories.map((s) => s.paragraph));
    }
    for (final CategoryInfo info in catalog.categories) {
      yield* info.refs;
    }
    yield* of(catalog.battlesIntro);
    yield* of(catalog.companionsIntro);
  }

  test('covers the ten battles the spec lists, in chronological order', () {
    final List<String> ids = catalog.battles.map((b) => b.id).toList();
    expect(
      ids,
      containsAll(<String>[
        'badr',
        'uhud',
        'khandaq',
        'qurayza',
        'mustaliq',
        'khaybar',
        'fath_makkah',
        'hunayn',
        'taif',
        'tabuk',
      ]),
    );
    for (int i = 1; i < catalog.battles.length; i++) {
      final HijriDate a = catalog.battles[i - 1].hijri;
      final HijriDate b = catalog.battles[i].hijri;
      expect(
        a.year < b.year || (a.year == b.year && a.month <= b.month),
        isTrue,
        reason: '${ids[i - 1]} before ${ids[i]}',
      );
    }
  });

  test('marks each battle as a ghazwa or a sariyya', () {
    expect(catalog.battle('mutah')!.kind, BattleKind.sariyya);
    expect(catalog.battle('badr')!.kind, BattleKind.ghazwa);
    expect(
      catalog.battles.where((b) => b.kind == BattleKind.ghazwa),
      hasLength(10),
    );
  });

  test('has at least 20 men and 8 women companions', () {
    final int women = catalog.companions
        .where((c) => c.gender == Gender.female)
        .length;
    expect(women, greaterThanOrEqualTo(8));
    expect(catalog.companions.length - women, greaterThanOrEqualTo(20));
  });

  test('every category has a note and members; the four caliphs are '
      'right', () {
    expect(catalog.categories, hasLength(CompanionCategory.values.length));
    for (final CategoryInfo info in catalog.categories) {
      expect(info.note, isNotEmpty);
      expect(
        catalog.companions.where((c) => c.categories.contains(info.category)),
        isNotEmpty,
        reason: info.category.id,
      );
    }
    expect(
      catalog.companions
          .where((c) => c.categories.contains(CompanionCategory.caliphs))
          .map((c) => c.id),
      <String>['abu_bakr', 'umar', 'uthman', 'ali'],
    );
    expect(
      catalog.companions
          .where((c) => c.categories.contains(CompanionCategory.tenPromised))
          .length,
      10,
    );
    for (final Companion c in catalog.companions) {
      expect(
        c.categories.contains(CompanionCategory.women),
        c.gender == Gender.female,
        reason: c.id,
      );
    }
  });

  test('every battle has the sections the details page shows', () {
    for (final Battle b in catalog.battles) {
      expect(b.background, isNotEmpty, reason: b.id);
      expect(b.events, isNotEmpty, reason: b.id);
      expect(b.outcome, isNotEmpty, reason: b.id);
      expect(b.lessons, isNotEmpty, reason: b.id);
      expect(b.sources, isNotEmpty, reason: b.id);
    }
    for (final Companion c in catalog.companions) {
      expect(c.biography, isNotEmpty, reason: c.id);
      expect(c.sources, isNotEmpty, reason: c.id);
    }
  });

  test('every number on an infographic quotes the text of its battle', () {
    for (final Battle b in catalog.battles) {
      final List<String> texts = <String>[
        for (final SiraParagraph p in b.outcome) p.text,
      ];
      for (final BattleStat s in b.stats) {
        final List<String> where = <String>[
          ...texts,
          ?(s.side == StatSide.muslims ? b.forces?.muslims : b.forces?.enemy),
        ];
        for (final String words in <String>[s.quote, ?s.detail]) {
          expect(
            where.any((t) => t.contains(words)),
            isTrue,
            reason: '${b.id} ${s.kind.name}: $words',
          );
        }
      }
    }
  });

  test('Badr shows the figures its text gives', () {
    final Battle badr = catalog.battle('badr')!;
    int? value(StatKind k, StatSide s) => badr.stat(k, s)?.value;
    expect(value(StatKind.army, StatSide.muslims), 310);
    expect(
      badr.stat(StatKind.army, StatSide.muslims)!.qualifier,
      StatQualifier.over,
    );
    expect(value(StatKind.army, StatSide.enemy), 1000);
    expect(value(StatKind.martyrs, StatSide.muslims), 14);
    expect(value(StatKind.killed, StatSide.enemy), 70);
    expect(value(StatKind.captives, StatSide.enemy), 70);
    // Battles whose text gives no number show none.
    expect(catalog.battle('qurayza')!.stats, isEmpty);
  });

  test('battle figures and companion battles point at each other', () {
    for (final Battle b in catalog.battles) {
      for (final String id in b.companionIds) {
        final Companion? c = catalog.companion(id);
        expect(c, isNotNull, reason: '${b.id} -> $id');
        expect(c!.battles.map((p) => p.battleId), contains(b.id));
      }
    }
    for (final Companion c in catalog.companions) {
      for (final Participation p in c.battles) {
        expect(catalog.battle(p.battleId)!.companionIds, contains(c.id));
      }
    }
  });

  test('every citation names a known reference', () {
    for (final RefCite cite in allCites()) {
      expect(catalog.references, contains(cite.refId));
    }
  });

  test('hadith are exact copies of authentic library entries', () {
    final List<HadithExcerpt> hadith = allHadith().toList();
    expect(hadith, isNotEmpty);
    for (final HadithExcerpt h in hadith) {
      final Map<String, dynamic>? item = library[h.libraryId];
      expect(item, isNotNull, reason: '${h.libraryId}');
      expect(h.text, item!['hadeeth'], reason: '${h.libraryId}');
      expect(h.title, item['title']);
      expect(h.grade, item['grade']);
      expect(h.grade.trim(), 'صحيح', reason: '${h.libraryId}');
      expect(h.reference, item['reference'] ?? '');
    }
  });

  test('a hadith listed as narrated by a companion opens with their name', () {
    for (final Companion c in catalog.companions) {
      final Iterable<HadithExcerpt> narrated = c.hadith.where(
        (h) => h.role == HadithRole.narrated,
      );
      if (narrated.isEmpty) continue;
      final String? match = c.narratorMatch;
      expect(match, isNotNull, reason: c.id);
      final String needle = normalizeSiraSearch(match!);
      for (final HadithExcerpt h in narrated) {
        final String head = normalizeSiraSearch(h.text);
        expect(
          head.substring(0, head.length.clamp(0, 120)),
          contains(needle),
          reason: '${c.id} ${h.libraryId}',
        );
      }
    }
  });

  test('verses are exact copies of the bundled Quran', () {
    int count = 0;
    for (final Battle b in catalog.battles) {
      for (final QuranExcerpt q in b.quran) {
        expect(q.verses, hasLength(q.to - q.from + 1));
        for (int i = 0; i < q.verses.length; i++) {
          expect(q.verses[i], quran[q.surah]![q.from + i]);
          count++;
        }
      }
    }
    expect(count, greaterThan(0));
  });

  test('no text claims a likeness or an image of a person', () {
    // The section draws emblems only; the content must not point at
    // portraits either.
    final String raw = File(siraAssetPath).readAsStringSync();
    expect(raw, isNot(contains('صورة الصحابي')));
    expect(raw, isNot(contains('http')));
  });
}
