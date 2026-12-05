import '../../../../core/utils/arabic_text.dart';
import '../entities/sira_entities.dart';
import '../entities/sira_item.dart';
import 'sira_search.dart';

/// Battles matching every given filter. With a query, best matches first;
/// otherwise in chronological order.
List<Battle> filterBattles(
  SiraCatalog catalog, {
  SiraSearchIndex? index,
  String query = '',
  int? year,
  BattleKind? kind,
}) {
  bool keep(Battle b) =>
      (year == null || b.hijri.year == year) &&
      (kind == null || b.kind == kind);
  if (query.trim().isEmpty || index == null) {
    return <Battle>[
      for (final Battle b in catalog.battles)
        if (keep(b)) b,
    ];
  }
  return <Battle>[
    for (final SiraSearchHit hit in index.search(query, kind: SiraKind.battle))
      if (catalog.battle(hit.key.id) case final Battle b when keep(b)) b,
  ];
}

/// The letter a companion is filed under: the first letter of the name
/// without the article «ال», with hamza forms folded into alef.
String companionLetter(Companion companion) {
  final String key = companionSortKey(companion);
  return key.isEmpty ? '' : key[0];
}

/// Alphabetical key: the normalised name without a leading «ال».
String companionSortKey(Companion companion) {
  final String name = normalizeSiraSearch(companion.name).trim();
  return name.startsWith('ال') ? name.substring(2) : name;
}

/// Companions in Arabic alphabetical order (the letters' code points follow
/// the hijā'ī order).
List<Companion> alphabetical(Iterable<Companion> companions) =>
    companions.toList()
      ..sort((a, b) => companionSortKey(a).compareTo(companionSortKey(b)));

/// The letters that start at least one companion's name, in order.
List<String> companionLetters(Iterable<Companion> companions) =>
    (companions.map(companionLetter).where((l) => l.isNotEmpty).toSet().toList()
      ..sort());

/// Companions matching every given filter. With a query, best matches
/// first; otherwise alphabetically when [alphabeticalOrder] is set, else in
/// the catalog's curated order.
List<Companion> filterCompanions(
  SiraCatalog catalog, {
  SiraSearchIndex? index,
  String query = '',
  CompanionCategory? category,
  String? letter,
  bool alphabeticalOrder = false,
}) {
  bool keep(Companion c) =>
      (category == null || c.categories.contains(category)) &&
      (letter == null || companionLetter(c) == letter);
  if (query.trim().isEmpty || index == null) {
    final Iterable<Companion> kept = catalog.companions.where(keep);
    return alphabeticalOrder ? alphabetical(kept) : kept.toList();
  }
  return <Companion>[
    for (final SiraSearchHit hit in index.search(
      query,
      kind: SiraKind.companion,
    ))
      if (catalog.companion(hit.key.id) case final Companion c when keep(c)) c,
  ];
}

/// The letter on a companion's emblem: the first of the name as written,
/// without diacritics or the article «ال».
String companionInitial(Companion companion) {
  final String name = plainArabic(companion.name).trim();
  final String bare = name.startsWith('ال') && name.length > 2
      ? name.substring(2)
      : name;
  return bare.isEmpty ? '' : String.fromCharCode(bare.runes.first);
}
