import 'dart:typed_data';

import '../entities/ayah_entity.dart';

/// The plain form of a text or a query, for lists whose spelling is already
/// the modern one. Never shown.
String normalizeArabicSearch(String text) => text
    .replaceAll(
      RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'),
      '',
    )
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .toLowerCase();

class QuranSearchResult {
  const QuranSearchResult(this.surahNumber, this.ayah, this.start, this.end);
  final int surahNumber;
  final AyahEntity ayah;
  final int start;
  final int end;
}

/// Searches with a one-off index; screens keep a [QuranSearchIndex].
List<QuranSearchResult> searchQuran(
  Map<int, List<AyahEntity>> source,
  String query,
) => QuranSearchIndex(source).search(query);

/// How well an ayah matches: the whole word, the start of a word, or
/// inside a word. Better matches are listed first.
enum QuranMatchRank { word, wordStart, inside }

/// Every ayah prepared once for searching.
class QuranSearchIndex {
  QuranSearchIndex(Map<int, List<AyahEntity>> source)
    : _entries = [
        for (final surah in source.entries)
          for (final ayah in surah.value)
            (surah: surah.key, ayah: ayah, text: SearchText(ayah.text)),
      ];

  final List<({int surah, AyahEntity ayah, SearchText text})> _entries;

  int get length => _entries.length;

  /// Ayahs containing [query] in modern or Uthmani spelling, whole-word
  /// matches first, then in mushaf order.
  List<QuranSearchResult> search(String query) {
    final needle = SearchQuery(query);
    if (needle.isEmpty) return [];
    final ranked = <(QuranMatchRank, QuranSearchResult)>[];
    for (final entry in _entries) {
      final match = entry.text.findQuery(needle);
      if (match == null) continue;
      ranked.add((
        match.rank,
        QuranSearchResult(entry.surah, entry.ayah, match.start, match.end),
      ));
    }
    ranked.sort((a, b) {
      final rank = a.$1.index.compareTo(b.$1.index);
      if (rank != 0) return rank;
      final surah = a.$2.surahNumber.compareTo(b.$2.surahNumber);
      return surah != 0
          ? surah
          : a.$2.ayah.numberInSurah.compareTo(b.$2.ayah.numberInSurah);
    });
    return [for (final r in ranked) r.$2];
  }
}

// The letters the rules below speak about.
const _hamza = 0x0621;
const _wawHamza = 0x0624;
const _yaHamza = 0x0626;
const _alif = 0x0627;
const _taaMarbuta = 0x0629;
const _taa = 0x062A;
const _lam = 0x0644;
const _haa = 0x0647;
const _waw = 0x0648;
const _alifMaqsura = 0x0649;
const _ya = 0x064A;
const _shadda = 0x0651;
const _hamzaAbove = 0x0654;
const _hamzaBelow = 0x0655;
const _daggerAlif = 0x0670;
const _alifWasla = 0x0671;
const _silentLetter = 0x06DF;
const _silentAlif = 0x06E0;
const _smallWaw = 0x06E5;
const _smallYa = 0x06E6;
const _smallHighYa = 0x06E7;
const _space = 0x20;

/// The letter may be missing from the other spelling.
const _optional = 1;

/// The letter comes from a mark above another letter, so a highlight never
/// starts or ends on it.
const _fromMark = 2;

/// A hamza, whatever carries it: the two spellings choose different seats
/// (رؤوف and رَءُوف), but neither writes one where the other has none.
const _hamzaLetter = 4;

bool _isMark(int c) =>
    (c >= 0x0610 && c <= 0x061A) ||
    (c >= 0x064B && c <= 0x065F) ||
    c == _daggerAlif ||
    (c >= 0x06D6 && c <= 0x06ED) ||
    c == 0x0640 ||
    // Invisible: the byte order mark and the direction marks.
    c == 0xFEFF ||
    (c >= 0x200B && c <= 0x200F);

/// The letters of a text, each marked with whether modern and Uthmani
/// spelling may disagree on it. The mushaf writes ٱلْعَٰلَمِينَ and ٱلصَّلَوٰةَ where
/// people type العالمين and الصلاة, so comparing plain letters misses some
/// of the commonest words.
class _Letters {
  _Letters(String text) {
    final codes = <int>[], flags = <int>[], offsets = <int>[];
    void add(int code, int flag, int offset) {
      codes.add(code);
      flags.add(flag);
      offsets.add(offset);
    }

    for (var i = 0; i < text.length; i++) {
      final c = text.codeUnitAt(i);
      if (_isMark(c)) {
        final int? letter = switch (c) {
          _daggerAlif => _alif,
          _hamzaAbove || _hamzaBelow => _hamza,
          _smallWaw => _waw,
          _smallYa || _smallHighYa => _ya,
          _ => null,
        };
        if (letter != null) {
          add(
            letter,
            _optional | _fromMark | (letter == _hamza ? _hamzaLetter : 0),
            i,
          );
        }
        // ٱلَّيْل: one lam with a shadda where people write two.
        if (c == _shadda && codes.isNotEmpty && codes.last == _lam) {
          add(_lam, _optional | _fromMark, i);
        }
        continue;
      }
      if (c == _space || c == 0x0A || c == 0x0D || c == 0x09) {
        // Pause marks stand between two spaces.
        if (codes.isNotEmpty && codes.last != _space) add(_space, 0, i);
        continue;
      }
      final bool silent = _hasMark(text, i, _silentLetter, _silentAlif);
      final bool carriesAlif =
          i + 1 < text.length && text.codeUnitAt(i + 1) == _daggerAlif;
      final int hamza = switch (c) {
        0x0622 || 0x0623 || 0x0625 => _hamzaLetter,
        _hamza || _wawHamza || _yaHamza => _hamzaLetter,
        _ => 0,
      };
      add(
        switch (c) {
          0x0622 || 0x0623 || 0x0625 || _alifWasla => _alif,
          _alifMaqsura => _ya,
          >= 0x41 && <= 0x5A => c + 32,
          _ => c,
        },
        silent ||
                c == _hamza ||
                // ٱلصَّلَوٰةَ and هَدَىٰنَا: the letter only carries the alif.
                (carriesAlif && (c == _waw || c == _alifMaqsura))
            ? _optional | hamza
            : hamza,
        i,
      );
    }
    this.codes = Uint16List.fromList(codes);
    this.flags = Uint8List.fromList(flags);
    this.offsets = Uint16List.fromList(offsets);
    skeleton = String.fromCharCodes([
      for (final code in codes)
        if (!_vanishes(code)) _loose(code),
    ]);
  }

  late final Uint16List codes;
  late final Uint8List flags;
  late final Uint16List offsets;

  /// The letters both spellings always share: a quick first test.
  late final String skeleton;

  int get length => codes.length;

  static bool _hasMark(String text, int i, int first, int second) {
    for (var j = i + 1; j < text.length; j++) {
      final c = text.codeUnitAt(j);
      if (c == first || c == second) return true;
      if (!_isMark(c)) return false;
    }
    return false;
  }

  static bool _vanishes(int c) =>
      c == _space ||
      c == _alif ||
      c == _waw ||
      c == _ya ||
      c == _hamza ||
      c == _wawHamza ||
      c == _yaHamza ||
      c == _lam;

  static int _loose(int c) => c == _taaMarbuta || c == _taa ? _haa : c;
}

/// What a person typed, ready to compare with a [SearchText].
class SearchQuery {
  SearchQuery(String query) : _letters = _Letters(query.trim()) {
    for (var i = 0; i < _letters.length; i++) {
      final c = _letters.codes[i];
      // يا أيها is one word in the mushaf.
      if (c == _space) _letters.flags[i] |= _optional;
      // The mushaf writes جَآءُو without the alif of جاءوا.
      if (c == _alif &&
          i > 0 &&
          _letters.codes[i - 1] == _waw &&
          (i + 1 == _letters.length || _letters.codes[i + 1] == _space)) {
        _letters.flags[i] |= _optional;
      }
      // A typed hamza has to be there, or ماء would find every ما.
      if (_letters.flags[i] & _hamzaLetter != 0) {
        _letters.flags[i] &= ~_optional;
      }
    }
  }

  final _Letters _letters;

  bool get isEmpty => _letters.length == 0;
}

/// A text prepared for searching, keeping where each letter came from so a
/// match can be shown in the original text, which stays untouched.
class SearchText {
  SearchText(this.original) : _letters = _Letters(original);

  final String original;
  final _Letters _letters;

  /// The best match of [query]: a whole word if there is one, else the start
  /// of a word, else the first inside a word.
  ({int start, int end, QuranMatchRank rank})? find(String query) =>
      findQuery(SearchQuery(query));

  ({int start, int end, QuranMatchRank rank})? findQuery(SearchQuery query) {
    if (query.isEmpty || !_letters.skeleton.contains(query._letters.skeleton)) {
      return null;
    }
    ({int start, int end, QuranMatchRank rank})? best;
    for (var i = 0; i < _letters.length; i++) {
      if (_letters.flags[i] & _fromMark != 0 || !_same(query._letters, 0, i)) {
        continue;
      }
      final after = _match(query._letters, 0, i);
      if (after < 0) continue;
      final (first, startsWord) = _wordStart(i);
      final rank = !startsWord
          ? QuranMatchRank.inside
          : _endsWord(after)
          ? QuranMatchRank.word
          : QuranMatchRank.wordStart;
      if (best != null && rank.index >= best.rank.index) continue;
      best = (
        start: _letters.offsets[first],
        end: _endOffset(after),
        rank: rank,
      );
      if (rank == QuranMatchRank.word) break;
    }
    return best;
  }

  /// The position after matching [query] from [q] at letter [t], or -1.
  int _match(_Letters query, int q, int t) {
    if (q == query.length) return t;
    if (t < _letters.length) {
      if (_same(query, q, t)) {
        final after = _match(query, q + 1, t + 1);
        if (after >= 0) return after;
      }
      if (_letters.flags[t] & _optional != 0) {
        final after = _match(query, q, t + 1);
        if (after >= 0) return after;
      }
    }
    return query.flags[q] & _optional != 0 ? _match(query, q + 1, t) : -1;
  }

  bool _same(_Letters query, int q, int t) {
    final typed = query.codes[q], written = _letters.codes[t];
    return typed == written ||
        switch (typed) {
          // نبأ is also نَبَؤُا۟ and نَبَإِى۟; a hamza typed on waw or ya may only
          // have lost its seat.
          _alif ||
          _hamza => query.flags[q] & _letters.flags[t] & _hamzaLetter != 0,
          _wawHamza || _yaHamza => written == _hamza,
          _taaMarbuta => written == _taa,
          _haa => written == _taaMarbuta,
          _waw => written == _wawHamza,
          _ya => written == _yaHamza,
          _ => false,
        };
  }

  /// Whether [i] opens a word, and the letter that word really opens with.
  (int, bool) _wordStart(int i) {
    var first = i;
    while (first > 0 && _letters.flags[first - 1] & _optional != 0) {
      first--;
    }
    return first == 0 || _letters.codes[first - 1] == _space
        ? (first, true)
        : (i, false);
  }

  bool _endsWord(int after) {
    var t = after;
    while (t < _letters.length && _letters.flags[t] & _optional != 0) {
      t++;
    }
    return t == _letters.length || _letters.codes[t] == _space;
  }

  int _endOffset(int after) {
    var t = after;
    while (t < _letters.length && _letters.flags[t] & _fromMark != 0) {
      t++;
    }
    return t < _letters.length ? _letters.offsets[t] : original.length;
  }
}
