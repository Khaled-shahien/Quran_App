import 'dart:convert';

import 'package:flutter/services.dart';

import '../../quran/domain/services/quran_search.dart';
import '../domain/prayer_city.dart';

/// The bundled city list, read once and kept for the app's lifetime.
///
/// `assets/prayer_cities.json` (schema 2) is built from GeoNames
/// (CC BY 4.0) by `tool/build_prayer_cities.py`: every city of 15,000+
/// people in the Arab world and every city of 100,000+ elsewhere, with
/// its IANA zone. A plain list of city objects (schema 1) is still read.
class PrayerCityCatalog {
  PrayerCityCatalog({Future<String> Function()? load})
    : _load =
          load ?? (() => rootBundle.loadString('assets/prayer_cities.json'));

  static final PrayerCityCatalog bundled = PrayerCityCatalog();

  final Future<String> Function() _load;
  List<PrayerCity>? _cities;
  List<
    ({
      String name,
      String latin,
      String country,
      String bareName,
      String bareLatin,
    })
  >?
  _searchKeys;

  /// Empty when the asset cannot be read (retried on the next call);
  /// manual coordinates stay usable.
  Future<List<PrayerCity>> cities() async {
    final cached = _cities;
    if (cached != null) return cached;
    try {
      final List<PrayerCity> parsed = parse(await _load());
      _searchKeys = null;
      return _cities = parsed;
    } catch (_) {
      return const [];
    }
  }

  /// Decodes either schema; rows that fail validation are skipped.
  static List<PrayerCity> parse(String raw) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is List) {
      return List.unmodifiable(
        decoded
            .whereType<Map<String, dynamic>>()
            .map(PrayerCity.fromJson)
            .whereType<PrayerCity>(),
      );
    }
    if (decoded is! Map<String, dynamic>) return const [];
    final Map<String, dynamic> countries =
        (decoded['countries'] as Map<String, dynamic>?) ?? const {};
    final List<dynamic> zones =
        (decoded['zones'] as List<dynamic>?) ?? const [];
    final List<dynamic> rows =
        (decoded['cities'] as List<dynamic>?) ?? const [];
    return List.unmodifiable(
      rows
          .whereType<List<dynamic>>()
          .map((row) => PrayerCity.fromRow(row, countries, zones))
          .whereType<PrayerCity>(),
    );
  }

  /// Cities whose Arabic name, Latin name or country contains [query]
  /// (Arabic-normalised, case-insensitive), at most [limit]: the city of that
  /// name, then names that begin with it, then the others; largest first.
  Future<List<PrayerCity>> search(String query, {int limit = 40}) async {
    final List<PrayerCity> all = await cities();
    final String needle = _normalize(query.trim());
    if (needle.isEmpty) return const [];
    final String bare = _bare(needle);
    final String? spelled = _spellings[bare];
    final String loose = spelled ?? bare;
    final keys = _searchKeys ??= [
      for (final PrayerCity c in all)
        (
          name: _normalize(c.name),
          latin: _normalize(c.englishName),
          country: _normalize(c.country),
          bareName: _bare(_normalize(c.name)),
          bareLatin: _bare(_normalize(c.englishName)),
        ),
    ];
    final List<({PrayerCity city, int rank})> hits = [];
    for (final (int i, key) in keys.indexed) {
      // The name as typed. The list leaves out the article of some names
      // (منصورة), but one that adds or changes it is another place: "El Ain"
      // is not Al Ain.
      final bool same =
          key.name == needle ||
          key.latin == needle ||
          key.name == bare ||
          key.latin == bare ||
          (spelled != null && key.bareLatin == spelled);
      bool any(bool Function(String key, String typed) match) =>
          match(key.name, needle) ||
          match(key.latin, needle) ||
          match(key.bareName, loose) ||
          match(key.bareLatin, loose);
      final int? rank = same
          ? 0
          : any((key, typed) => key.startsWith(typed))
          ? 1
          : any((key, typed) => key.contains(typed)) ||
                key.country.contains(needle)
          ? 2
          : null;
      if (rank != null) hits.add((city: all[i], rank: rank));
    }
    hits.sort((a, b) {
      final int byRank = a.rank.compareTo(b.rank);
      return byRank != 0
          ? byRank
          : b.city.population.compareTo(a.city.population);
    });
    return [for (final hit in hits.take(limit)) hit.city];
  }

  /// Like the Quran search, plus taa marbuta read as haa, since city
  /// names are often typed either way (مكة / مكه).
  static String _normalize(String text) =>
      normalizeArabicSearch(text).replaceAll('ة', 'ه');

  /// Without the article, apostrophes and hyphens, which the list and people
  /// write in different ways: منصورة / المنصورة, Ta'if / Taif.
  static String _bare(String normalized) {
    final String text = normalized
        .replaceAll(RegExp("['’`]"), '')
        .replaceAll('-', ' ')
        .replaceAll(
          RegExp(r'(?<=^| )(?:ال(?=[^ ]{2})|(?:al|el|ash|ad) (?=.))'),
          '',
        )
        .trim();
    return text.isEmpty ? normalized : text;
  }

  /// Usual spellings that the list writes in another way.
  static const Map<String, String> _spellings = {
    'mecca': 'makkah',
    'medina': 'madinah',
    'mansoura': 'mansurah',
    'fayoum': 'fayyum',
    'beni suef': 'bani suwayf',
    'qena': 'qina',
    'damanhour': 'damanhur',
    'kafr sheikh': 'kafr shaykh',
  };

  Future<CityMatch?> nearest(double latitude, double longitude) async =>
      NearestCity.find(latitude, longitude, await cities());
}
