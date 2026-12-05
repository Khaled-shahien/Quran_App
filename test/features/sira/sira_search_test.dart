import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/features/sira/domain/entities/sira_entities.dart';
import 'package:sakina_app/features/sira/domain/entities/sira_item.dart';
import 'package:sakina_app/features/sira/domain/services/sira_filters.dart';
import 'package:sakina_app/features/sira/domain/services/sira_search.dart';
import 'package:sakina_app/features/sira/domain/services/sira_text.dart';

import 'sira_test_helpers.dart';

void main() {
  late SiraCatalog catalog;
  late SiraSearchIndex index;

  setUpAll(() {
    catalog = realCatalog();
    index = SiraSearchIndex(catalog);
  });

  group('normalizeSiraSearch', () {
    test('ignores diacritics, hamza forms and ta marbuta', () {
      expect(normalizeSiraSearch('غَزْوَةُ'), normalizeSiraSearch('غزوه'));
      expect(normalizeSiraSearch('أُحُد'), normalizeSiraSearch('احد'));
      expect(normalizeSiraSearch('إسلام'), normalizeSiraSearch('اسلام'));
    });
  });

  group('SiraSearchIndex', () {
    test('finds a battle by name with or without diacritics', () {
      expect(index.search('بدر').first.key, const SiraItemKey.battle('badr'));
      expect(index.search('أُحُد').first.key, const SiraItemKey.battle('uhud'));
    });

    test('finds a companion by title', () {
      final List<SiraSearchHit> hits = index.search(
        'الصديق',
        kind: SiraKind.companion,
      );
      expect(hits.first.key, const SiraItemKey.companion('abu_bakr'));
      expect(hits.first.inTitle, isTrue);
    });

    test('names come before matches in the text, which carry a snippet', () {
      final List<SiraSearchHit> hits = index.search('خالد');
      expect(hits.first.key, const SiraItemKey.companion('khalid'));
      final SiraSearchHit inText = hits.firstWhere((h) => !h.inTitle);
      expect(inText.snippet, isNotEmpty);
    });

    test('every word must match; nonsense finds nothing', () {
      expect(index.search('بدر زززز'), isEmpty);
      expect(index.search('   '), isEmpty);
    });

    test('limits results to one kind when asked', () {
      expect(
        index.search('بدر', kind: SiraKind.battle).map((h) => h.key.kind),
        everyElement(SiraKind.battle),
      );
    });
  });

  group('filterBattles', () {
    test('without filters keeps the chronological order', () {
      expect(filterBattles(catalog), catalog.battles);
    });

    test('filters by Hijri year and by kind', () {
      expect(filterBattles(catalog, year: 2).map((b) => b.id), <String>[
        'badr',
      ]);
      expect(
        filterBattles(catalog, kind: BattleKind.sariyya).map((b) => b.id),
        <String>['mutah'],
      );
      expect(
        filterBattles(
          catalog,
          year: 8,
          kind: BattleKind.ghazwa,
        ).map((b) => b.id),
        <String>['fath_makkah', 'hunayn', 'taif'],
      );
    });

    test('combines a query with the filters', () {
      expect(
        filterBattles(
          catalog,
          index: index,
          query: 'الخندق',
          year: 5,
        ).map((b) => b.id).first,
        'khandaq',
      );
      expect(
        filterBattles(catalog, index: index, query: 'الخندق', year: 9),
        isEmpty,
      );
    });
  });

  group('companions', () {
    test('sorting ignores the article «ال»', () {
      final List<String> keys = alphabetical(
        catalog.companions,
      ).map(companionSortKey).toList();
      expect(keys, List<String>.of(keys)..sort());
      final Companion zubayr = catalog.companion('zubayr')!;
      expect(companionSortKey(zubayr).startsWith('ال'), isFalse);
    });

    test('the letter index lists each first letter once, in order', () {
      final List<String> letters = companionLetters(catalog.companions);
      expect(letters.toSet(), hasLength(letters.length));
      expect(letters, List<String>.of(letters)..sort());
      for (final Companion c in catalog.companions) {
        expect(letters, contains(companionLetter(c)));
      }
    });

    test('filters by category and by letter', () {
      expect(
        filterCompanions(
          catalog,
          category: CompanionCategory.mothers,
        ).every((c) => c.categories.contains(CompanionCategory.mothers)),
        isTrue,
      );
      final String letter = companionLetter(catalog.companion('umar')!);
      final List<Companion> withLetter = filterCompanions(
        catalog,
        letter: letter,
      );
      expect(withLetter.map((c) => c.id), contains('umar'));
      expect(withLetter.every((c) => companionLetter(c) == letter), isTrue);
    });

    test('the emblem letter is the first of the name without «ال»', () {
      expect(companionInitial(catalog.companion('zubayr')!), 'ز');
      expect(companionInitial(catalog.companion('umar')!), 'ع');
    });
  });

  test('citations read «title، chapter» and join with a semicolon', () {
    const RefCite withChapter = RefCite(refId: 'bukhari', at: 'كتاب المغازي');
    const RefCite bare = RefCite(refId: 'quran');
    final String title = catalog.references['bukhari']!.title;
    expect(
      citationText(catalog, withChapter),
      '$title$arabicComma'
      'كتاب المغازي',
    );
    expect(
      citationsLine(catalog, <RefCite>[withChapter, bare]),
      contains(arabicSemicolon),
    );
  });

  test('related content goes both ways', () {
    final Battle badr = catalog.battle('badr')!;
    final List<Companion> people = catalog.companionsOf(badr);
    expect(people.map((c) => c.id), containsAll(<String>['hamza', 'ali']));
    for (final Companion c in people) {
      expect(catalog.battlesOf(c), contains(badr));
    }
  });
}
