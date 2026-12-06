import 'dart:convert';

import '../domain/entities/sira_entities.dart';

/// Parses and validates `assets/sira/sira_catalog.json`.
///
/// Throws [FormatException] on any structural problem, an unknown id or a
/// broken cross-link, so broken content never renders half-way.
SiraCatalog parseSiraCatalog(String raw) {
  final Object? decoded = jsonDecode(raw);
  if (decoded is! Map || decoded['schemaVersion'] != 1) {
    throw const FormatException('Unsupported sira catalog schema');
  }
  final Map<String, Object?> root = decoded.cast<String, Object?>();

  final Map<String, SiraReference> references = <String, SiraReference>{};
  for (final Object? r in _list(root['references'], 'references')) {
    final Map<String, Object?> map = _map(r, 'reference');
    final String id = _string(map['id'], 'reference.id');
    if (references.containsKey(id)) {
      throw FormatException('Duplicate reference $id');
    }
    references[id] = SiraReference(
      id: id,
      title: _string(map['title'], 'reference.title'),
      author: _optString(map['author']),
    );
  }

  final _Reader read = _Reader(references.keys.toSet());

  final List<Battle> battles = <Battle>[
    for (final Object? b in _list(root['battles'], 'battles')) read.battle(b),
  ];
  final List<Companion> companions = <Companion>[
    for (final Object? c in _list(root['companions'], 'companions'))
      read.companion(c),
  ];
  final List<CategoryInfo> categories = <CategoryInfo>[
    for (final Object? c in _list(root['categories'], 'categories'))
      read.category(c),
  ];

  _checkUnique(battles.map((b) => b.id), 'battle');
  _checkUnique(companions.map((c) => c.id), 'companion');
  _checkUnique(categories.map((c) => c.category.id), 'category');
  if (categories.length != CompanionCategory.values.length) {
    throw const FormatException('Every companion category needs its info');
  }

  final Set<String> battleIds = battles.map((b) => b.id).toSet();
  final Map<String, Companion> byId = {for (final c in companions) c.id: c};
  for (final Battle battle in battles) {
    for (final String companionId in battle.companionIds) {
      final Companion? companion = byId[companionId];
      if (companion == null) {
        throw FormatException('${battle.id} names unknown $companionId');
      }
      // Both directions must agree: the build derives one from the other.
      if (!companion.battles.any((p) => p.battleId == battle.id)) {
        throw FormatException('$companionId is missing ${battle.id}');
      }
    }
  }
  for (final Companion companion in companions) {
    for (final Participation p in companion.battles) {
      if (!battleIds.contains(p.battleId)) {
        throw FormatException('${companion.id} names unknown ${p.battleId}');
      }
      final Battle battle = battles.firstWhere((b) => b.id == p.battleId);
      if (!battle.companionIds.contains(companion.id)) {
        throw FormatException('${p.battleId} is missing ${companion.id}');
      }
    }
  }

  return SiraCatalog(
    references: references,
    battlesIntro: read.paragraphs(root['battlesIntro'], 'battlesIntro'),
    companionsIntro: read.paragraphs(
      root['companionsIntro'],
      'companionsIntro',
    ),
    categories: categories,
    battles: battles,
    companions: companions,
  );
}

class _Reader {
  _Reader(this._refIds);

  final Set<String> _refIds;

  RefCite cite(Object? json) {
    final Map<String, Object?> map = _map(json, 'cite');
    final String id = _string(map['ref'], 'cite.ref');
    if (!_refIds.contains(id)) throw FormatException('Unknown reference $id');
    return RefCite(refId: id, at: _optString(map['at']));
  }

  List<RefCite> cites(Object? json) => json == null
      ? const <RefCite>[]
      : <RefCite>[for (final Object? c in _anyList(json, 'refs')) cite(c)];

  SiraParagraph paragraph(Object? json, String name) {
    final Map<String, Object?> map = _map(json, name);
    return SiraParagraph(
      text: _string(map['text'], '$name.text'),
      status: _status(map['status']),
      refs: cites(map['refs']),
    );
  }

  EvidenceStatus _status(Object? json) => switch (json) {
    null || 'established' => EvidenceStatus.established,
    'reported' => EvidenceStatus.reported,
    'disputed' => EvidenceStatus.disputed,
    final Object? other => throw FormatException('Status $other'),
  };

  List<SiraParagraph> paragraphs(
    Object? json,
    String name, {
    bool required = true,
  }) {
    final List<Object?> list = required
        ? _list(json, name)
        : _anyList(json ?? const <Object?>[], name);
    return <SiraParagraph>[for (final Object? p in list) paragraph(p, name)];
  }

  SiraEvent event(Object? json, String name) {
    final Map<String, Object?> map = _map(json, name);
    return SiraEvent(
      title: _string(map['title'], '$name.title'),
      paragraph: paragraph(map, name),
    );
  }

  QuranExcerpt quran(Object? json) {
    final Map<String, Object?> map = _map(json, 'quran');
    final int surah = _int(map['surah'], 'quran.surah');
    final int from = _int(map['from'], 'quran.from');
    final int to = _int(map['to'], 'quran.to');
    if (surah < 1 || surah > 114 || from < 1 || to < from) {
      throw FormatException('Invalid verse range $surah:$from-$to');
    }
    final List<String> verses = _strings(map['verses'], 'quran.verses');
    if (verses.length != to - from + 1) {
      throw FormatException('Verse count for $surah:$from-$to');
    }
    return QuranExcerpt(
      surah: surah,
      from: from,
      to: to,
      surahName: _string(map['surahName'], 'quran.surahName'),
      verses: verses,
      note: _optString(map['note']),
    );
  }

  HadithExcerpt hadith(Object? json) {
    final Map<String, Object?> map = _map(json, 'hadith');
    return HadithExcerpt(
      libraryId: _int(map['id'], 'hadith.id'),
      role: switch (map['role']) {
        'narrated' => HadithRole.narrated,
        'about' => HadithRole.about,
        final Object? other => throw FormatException('Hadith role $other'),
      },
      title: _string(map['title'], 'hadith.title'),
      text: _string(map['text'], 'hadith.text'),
      grade: _string(map['grade'], 'hadith.grade'),
      attribution: _optString(map['attribution']) ?? '',
      reference: _optString(map['reference']) ?? '',
      note: _optString(map['note']),
    );
  }

  Battle battle(Object? json) {
    final Map<String, Object?> map = _map(json, 'battle');
    final String id = _string(map['id'], 'battle.id');
    final Map<String, Object?> hijri = _map(map['hijri'], '$id.hijri');
    final Map<String, Object?> location = _map(map['location'], '$id.place');
    final int month = _int(hijri['month'], '$id.hijri.month');
    if (month < 1 || month > 12) throw FormatException('$id month $month');
    final Object? forces = map['forces'];
    return Battle(
      id: id,
      kind: switch (map['kind']) {
        'ghazwa' => BattleKind.ghazwa,
        'sariyya' => BattleKind.sariyya,
        final Object? other => throw FormatException('$id kind $other'),
      },
      name: _string(map['name'], '$id.name'),
      altNames: _strings(map['altNames'], '$id.altNames', allowEmpty: true),
      hijri: HijriDate(
        year: _int(hijri['year'], '$id.hijri.year'),
        month: month,
        label: _string(hijri['label'], '$id.hijri.label'),
      ),
      gregorian: _optString(map['gregorian']),
      locationName: _string(location['name'], '$id.location.name'),
      locationNote: _optString(location['note']),
      period: _string(map['period'], '$id.period'),
      enemy: _optString(map['enemy']),
      motif: BattleMotif.values.firstWhere(
        (m) => m.name == map['motif'],
        orElse: () => throw FormatException('$id motif ${map['motif']}'),
      ),
      summary: _string(map['summary'], '$id.summary'),
      forces: forces == null
          ? null
          : BattleForces(
              muslims: _optString(_map(forces, '$id.forces')['muslims']),
              enemy: _optString(_map(forces, '$id.forces')['enemy']),
            ),
      stats: <BattleStat>[
        for (final Object? st in _anyList(map['stats'] ?? const [], 'stats'))
          _stat(st, id),
      ],
      background: paragraphs(map['background'], '$id.background'),
      events: <SiraEvent>[
        for (final Object? e in _list(map['events'], '$id.events'))
          event(e, '$id.event'),
      ],
      figures: <BattleFigure>[
        for (final Object? f in _list(map['figures'], '$id.figures'))
          _figure(f, id),
      ],
      outcome: paragraphs(map['outcome'], '$id.outcome'),
      lessons: _strings(map['lessons'], '$id.lessons'),
      disputes: paragraphs(map['disputes'], '$id.disputes', required: false),
      quran: <QuranExcerpt>[
        for (final Object? q in _anyList(map['quran'] ?? const [], 'quran'))
          quran(q),
      ],
      hadith: <HadithExcerpt>[
        for (final Object? h in _anyList(map['hadith'] ?? const [], 'hadith'))
          hadith(h),
      ],
      sources: cites(map['sources']),
    );
  }

  BattleFigure _figure(Object? json, String battleId) {
    final Map<String, Object?> map = _map(json, '$battleId.figure');
    final String? companionId = _optString(map['companion']);
    final String? name = _optString(map['name']);
    if (companionId == null && name == null) {
      throw FormatException('$battleId figure without a name');
    }
    return BattleFigure(
      companionId: companionId,
      name: name,
      role: _string(map['role'], '$battleId.figure.role'),
    );
  }

  BattleStat _stat(Object? json, String battleId) {
    final Map<String, Object?> map = _map(json, '$battleId.stat');
    final int value = _int(map['value'], '$battleId.stat.value');
    if (value <= 0) throw FormatException('$battleId stat value $value');
    return BattleStat(
      kind: StatKind.values.firstWhere(
        (k) => k.name == map['kind'],
        orElse: () => throw FormatException('$battleId stat ${map['kind']}'),
      ),
      side: StatSide.values.firstWhere(
        (k) => k.name == map['side'],
        orElse: () => throw FormatException('$battleId side ${map['side']}'),
      ),
      value: value,
      qualifier: switch (map['qualifier']) {
        null => StatQualifier.exact,
        'about' => StatQualifier.about,
        'over' => StatQualifier.over,
        final Object? other => throw FormatException('Qualifier $other'),
      },
      status: _status(map['status']),
      quote: _string(map['quote'], '$battleId.stat.quote'),
      detail: _optString(map['detail']),
    );
  }

  Companion companion(Object? json) {
    final Map<String, Object?> map = _map(json, 'companion');
    final String id = _string(map['id'], 'companion.id');
    final Object? birth = map['birth'];
    final Object? death = map['death'];
    return Companion(
      id: id,
      name: _string(map['name'], '$id.name'),
      fullName: _string(map['fullName'], '$id.fullName'),
      gender: switch (map['gender']) {
        'm' => Gender.male,
        'f' => Gender.female,
        final Object? other => throw FormatException('$id gender $other'),
      },
      kunya: _optString(map['kunya']),
      titles: _strings(map['titles'], '$id.titles', allowEmpty: true),
      lineage: _optString(map['lineage']),
      birth: birth == null ? null : paragraph(birth, '$id.birth'),
      death: death == null ? null : paragraph(death, '$id.death'),
      categories: <CompanionCategory>{
        for (final String c in _strings(
          map['categories'],
          '$id.categories',
          allowEmpty: true,
        ))
          CompanionCategory.byId(c) ??
              (throw FormatException('$id category $c')),
      },
      featured: map['featured'] == true,
      summary: _string(map['summary'], '$id.summary'),
      narratorMatch: _optString(map['narratorMatch']),
      biography: <SiraSection>[
        for (final Object? s in _list(map['biography'], '$id.biography'))
          SiraSection(
            title: _string(_map(s, '$id.section')['title'], '$id.section'),
            paragraphs: paragraphs(
              _map(s, '$id.section')['paragraphs'],
              '$id.section',
            ),
          ),
      ],
      achievements: _strings(
        map['achievements'],
        '$id.achievements',
        allowEmpty: true,
      ),
      battles: <Participation>[
        for (final Object? p in _anyList(map['battles'] ?? const [], 'battles'))
          Participation(
            battleId: _string(_map(p, '$id.battle')['battle'], '$id.battle'),
            role: _string(_map(p, '$id.battle')['role'], '$id.battle.role'),
          ),
      ],
      stories: <SiraEvent>[
        for (final Object? s in _anyList(map['stories'] ?? const [], 'stories'))
          event(s, '$id.story'),
      ],
      hadith: <HadithExcerpt>[
        for (final Object? h in _anyList(map['hadith'] ?? const [], 'hadith'))
          hadith(h),
      ],
      lessons: _strings(map['lessons'], '$id.lessons', allowEmpty: true),
      disputes: paragraphs(map['disputes'], '$id.disputes', required: false),
      sources: cites(map['sources']),
    );
  }

  CategoryInfo category(Object? json) {
    final Map<String, Object?> map = _map(json, 'category');
    final String id = _string(map['id'], 'category.id');
    return CategoryInfo(
      category:
          CompanionCategory.byId(id) ??
          (throw FormatException('Unknown category $id')),
      title: _string(map['title'], '$id.title'),
      note: _string(map['note'], '$id.note'),
      refs: cites(map['refs']),
    );
  }
}

void _checkUnique(Iterable<String> ids, String what) {
  final Set<String> seen = <String>{};
  for (final String id in ids) {
    if (!seen.add(id)) throw FormatException('Duplicate $what $id');
  }
}

Map<String, Object?> _map(Object? value, String name) {
  if (value is! Map) throw FormatException('$name must be an object');
  return value.cast<String, Object?>();
}

List<Object?> _anyList(Object? value, String name) {
  if (value is! List) throw FormatException('$name must be a list');
  return value;
}

List<Object?> _list(Object? value, String name) {
  final List<Object?> list = _anyList(value, name);
  if (list.isEmpty) throw FormatException('$name must not be empty');
  return list;
}

String _string(Object? value, String name) {
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('$name must be a non-empty string');
  }
  return value.trim();
}

String? _optString(Object? value) {
  if (value == null) return null;
  if (value is! String) throw const FormatException('Expected a string');
  final String trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

int _int(Object? value, String name) {
  if (value is! int) throw FormatException('$name must be an integer');
  return value;
}

List<String> _strings(Object? value, String name, {bool allowEmpty = false}) {
  if (value == null && allowEmpty) return const <String>[];
  final List<Object?> list = allowEmpty
      ? _anyList(value, name)
      : _list(value, name);
  return <String>[for (final Object? v in list) _string(v, name)];
}
