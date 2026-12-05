import '../../../quran/domain/services/quran_search.dart';
import '../entities/sira_entities.dart';
import '../entities/sira_item.dart';

/// Search normalisation for names and prose: marks, tatweel and hamza forms
/// are ignored (as everywhere in the app), and taa marbuta matches haa, so
/// «طلحه» finds «طلحة».
String normalizeSiraSearch(String text) =>
    normalizeArabicSearch(text).replaceAll('ة', 'ه');

/// One search result.
class SiraSearchHit {
  const SiraSearchHit({
    required this.key,
    required this.title,
    required this.inTitle,
    this.snippet,
  });

  final SiraItemKey key;
  final String title;

  /// True when the query matched the item's names, not only its text.
  final bool inTitle;

  /// A stretch of the text around the match, for text-only matches.
  final String? snippet;
}

class _Field {
  _Field(this.text) : normalized = normalizeSiraSearch(text);

  final String text;
  final String normalized;
}

class _Entry {
  _Entry(this.key, this.title, List<String> names, List<String> body)
    : names = normalizeSiraSearch(names.join(' ')),
      body = [for (final String t in body) _Field(t)];

  final SiraItemKey key;
  final String title;
  final String names;
  final List<_Field> body;
}

/// An offline index over every battle and companion: names first, then the
/// narrative. Built once per catalog.
class SiraSearchIndex {
  SiraSearchIndex(SiraCatalog catalog)
    : _entries = [
        for (final Battle b in catalog.battles)
          _Entry(
            SiraItemKey.battle(b.id),
            b.name,
            [b.name, ...b.altNames, b.locationName],
            [
              b.summary,
              b.period,
              ?b.enemy,
              for (final p in b.background) p.text,
              for (final e in b.events) ...[e.title, e.paragraph.text],
              for (final p in b.outcome) p.text,
              for (final f in b.figures) ...[?f.name, f.role],
            ],
          ),
        for (final Companion c in catalog.companions)
          _Entry(
            SiraItemKey.companion(c.id),
            c.name,
            [c.name, c.fullName, ?c.kunya, ...c.titles],
            [
              c.summary,
              ?c.lineage,
              for (final s in c.biography)
                for (final p in s.paragraphs) p.text,
              ...c.achievements,
              for (final s in c.stories) ...[s.title, s.paragraph.text],
            ],
          ),
      ];

  final List<_Entry> _entries;

  /// Characters of context kept on each side of a match in a snippet.
  static const int context = 50;

  /// Items whose names or text contain every word of [query], name matches
  /// first. [kind] limits the search to one section.
  List<SiraSearchHit> search(String query, {SiraKind? kind}) {
    final List<String> words = normalizeSiraSearch(
      query,
    ).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return const <SiraSearchHit>[];
    final List<SiraSearchHit> titles = <SiraSearchHit>[];
    final List<SiraSearchHit> texts = <SiraSearchHit>[];
    for (final _Entry e in _entries) {
      if (kind != null && e.key.kind != kind) continue;
      if (words.every(e.names.contains)) {
        titles.add(SiraSearchHit(key: e.key, title: e.title, inTitle: true));
        continue;
      }
      final String all =
          '${e.names} ${e.body.map((f) => f.normalized).join(' ')}';
      if (!words.every(all.contains)) continue;
      texts.add(
        SiraSearchHit(
          key: e.key,
          title: e.title,
          inTitle: false,
          snippet: _snippet(e, words),
        ),
      );
    }
    return <SiraSearchHit>[...titles, ...texts];
  }

  static String? _snippet(_Entry e, List<String> words) {
    for (final String word in words) {
      for (final _Field f in e.body) {
        final int at = f.normalized.indexOf(word);
        if (at < 0) continue;
        // The normalised text only drops marks, so positions stay close;
        // widen to word boundaries in the original.
        final int ratio = f.text.length - f.normalized.length;
        int from = (at - context).clamp(0, f.text.length);
        int to = (at + word.length + context + ratio).clamp(0, f.text.length);
        while (from > 0 && f.text[from - 1] != ' ') {
          from--;
        }
        while (to < f.text.length && f.text[to] != ' ') {
          to++;
        }
        final String lead = from > 0 ? '… ' : '';
        final String tail = to < f.text.length ? ' …' : '';
        return '$lead${f.text.substring(from, to).trim()}$tail';
      }
    }
    return null;
  }
}
