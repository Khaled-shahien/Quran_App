/// Content of the "السيرة والصحابة" section: Prophetic battles and
/// Companions, read from `assets/sira/sira_catalog.json`.
///
/// Hadith and verse texts in these entities are copies made by
/// `tool/build_sira_content.py` from the bundled hadith library and Quran
/// asset; they are never typed by hand.
library;

/// How firmly a statement is established.
enum EvidenceStatus {
  /// Reported in the authenticated sources or agreed on by historians.
  established,

  /// Found in the books of sira, without an authenticated chain.
  reported,

  /// Historians or scholars differ on it.
  disputed,
}

/// A book cited by the content.
class SiraReference {
  const SiraReference({required this.id, required this.title, this.author});

  final String id;
  final String title;
  final String? author;
}

/// A pointer to a reference, with the chapter or section when known.
/// Page numbers are never given: they differ between editions.
class RefCite {
  const RefCite({required this.refId, this.at});

  final String refId;
  final String? at;
}

/// A paragraph of narrative with its evidence and citations.
class SiraParagraph {
  const SiraParagraph({
    required this.text,
    this.status = EvidenceStatus.established,
    this.refs = const <RefCite>[],
  });

  final String text;
  final EvidenceStatus status;
  final List<RefCite> refs;
}

/// A titled paragraph: a step in a timeline or a story.
class SiraEvent {
  const SiraEvent({required this.title, required this.paragraph});

  final String title;
  final SiraParagraph paragraph;
}

/// A titled group of paragraphs in a biography.
class SiraSection {
  const SiraSection({required this.title, required this.paragraphs});

  final String title;
  final List<SiraParagraph> paragraphs;
}

/// Verses copied from the Quran asset.
class QuranExcerpt {
  const QuranExcerpt({
    required this.surah,
    required this.from,
    required this.to,
    required this.surahName,
    required this.verses,
    this.note,
  });

  final int surah;
  final int from;
  final int to;
  final String surahName;
  final List<String> verses;
  final String? note;
}

/// Whether a companion narrated a hadith or the hadith is about them (or,
/// for a battle, about the battle).
enum HadithRole { narrated, about }

/// A hadith copied from the bundled HadeethEnc library.
class HadithExcerpt {
  const HadithExcerpt({
    required this.libraryId,
    required this.role,
    required this.title,
    required this.text,
    required this.grade,
    required this.attribution,
    required this.reference,
    this.note,
  });

  final int libraryId;
  final HadithRole role;
  final String title;
  final String text;
  final String grade;
  final String attribution;

  /// The library's own takhrij, with book, volume and number.
  final String reference;
  final String? note;
}

/// غزوة: the Prophet ﷺ went out himself. سرية: he sent a detachment
/// under one of his companions.
enum BattleKind { ghazwa, sariyya }

/// The drawing that stands for a battle on its medallion. A place or
/// object, never a person.
enum BattleMotif {
  wells,
  mountain,
  trench,
  fortress,
  water,
  banner,
  kaaba,
  valley,
  walls,
  route,
}

class HijriDate {
  const HijriDate({
    required this.year,
    required this.month,
    required this.label,
  });

  final int year;
  final int month;

  /// As shown, e.g. «17 رمضان 2هـ»; may state a disagreement.
  final String label;
}

class BattleFigure {
  const BattleFigure({required this.role, this.companionId, this.name});

  /// Set when the figure has a profile in the companions section.
  final String? companionId;

  /// Set for figures without a profile.
  final String? name;
  final String role;
}

class BattleForces {
  const BattleForces({this.muslims, this.enemy});

  final String? muslims;
  final String? enemy;
}

/// What a figure in a battle counts.
enum StatKind { army, horses, camels, martyrs, killed, captives }

/// Which army a figure belongs to.
enum StatSide { muslims, enemy }

/// How exact a figure is: «قرابة» (about) or «بضعة» over a round number.
enum StatQualifier { exact, about, over }

/// A number shown on the battle's infographic. [quote] is the wording of
/// the battle's own text it was read from (the build checks that it is
/// there), so the number never stands without its words.
class BattleStat {
  const BattleStat({
    required this.kind,
    required this.side,
    required this.value,
    required this.quote,
    this.qualifier = StatQualifier.exact,
    this.status = EvidenceStatus.established,
    this.detail,
  });

  final StatKind kind;
  final StatSide side;
  final int value;
  final StatQualifier qualifier;
  final EvidenceStatus status;
  final String quote;

  /// More of the same text, such as how the number divides.
  final String? detail;
}

class Battle {
  const Battle({
    required this.id,
    required this.kind,
    required this.name,
    required this.hijri,
    required this.locationName,
    required this.period,
    required this.motif,
    required this.summary,
    required this.background,
    required this.events,
    required this.figures,
    required this.outcome,
    required this.lessons,
    this.altNames = const <String>[],
    this.gregorian,
    this.locationNote,
    this.enemy,
    this.forces,
    this.stats = const <BattleStat>[],
    this.disputes = const <SiraParagraph>[],
    this.quran = const <QuranExcerpt>[],
    this.hadith = const <HadithExcerpt>[],
    this.sources = const <RefCite>[],
  });

  /// Stable slug, used in routes and saved favourites.
  final String id;
  final BattleKind kind;
  final String name;
  final List<String> altNames;
  final HijriDate hijri;

  /// Approximate Gregorian month and year; null when the year is disputed.
  final String? gregorian;
  final String locationName;
  final String? locationNote;
  final String period;
  final String? enemy;
  final BattleMotif motif;
  final String summary;
  final BattleForces? forces;

  /// The figures read from [forces] and [outcome], for the infographic.
  final List<BattleStat> stats;
  final List<SiraParagraph> background;
  final List<SiraEvent> events;
  final List<BattleFigure> figures;
  final List<SiraParagraph> outcome;
  final List<String> lessons;
  final List<SiraParagraph> disputes;
  final List<QuranExcerpt> quran;
  final List<HadithExcerpt> hadith;
  final List<RefCite> sources;

  /// Profiles of the companions named among the figures, in order.
  Iterable<String> get companionIds =>
      figures.map((f) => f.companionId).whereType<String>();

  /// The figure of [kind] for [side], if the text gives one.
  BattleStat? stat(StatKind kind, StatSide side) {
    for (final BattleStat s in stats) {
      if (s.kind == kind && s.side == side) return s;
    }
    return null;
  }
}

/// Browsing filters; a companion may be in several.
enum CompanionCategory {
  tenPromised('ten_promised'),
  caliphs('caliphs'),
  mothers('mothers'),
  senior('senior'),
  scholars('scholars'),
  leaders('leaders'),
  women('women'),
  badr('badr');

  const CompanionCategory(this.id);

  final String id;

  static CompanionCategory? byId(String id) {
    for (final CompanionCategory c in values) {
      if (c.id == id) return c;
    }
    return null;
  }
}

/// A category's title and the note that explains it.
class CategoryInfo {
  const CategoryInfo({
    required this.category,
    required this.title,
    required this.note,
    this.refs = const <RefCite>[],
  });

  final CompanionCategory category;
  final String title;
  final String note;
  final List<RefCite> refs;
}

/// A companion's part in a battle, as the battle's figure list states it.
class Participation {
  const Participation({required this.battleId, required this.role});

  final String battleId;
  final String role;
}

enum Gender { male, female }

class Companion {
  const Companion({
    required this.id,
    required this.name,
    required this.fullName,
    required this.gender,
    required this.categories,
    required this.summary,
    required this.biography,
    this.kunya,
    this.titles = const <String>[],
    this.lineage,
    this.birth,
    this.death,
    this.featured = false,
    this.narratorMatch,
    this.achievements = const <String>[],
    this.battles = const <Participation>[],
    this.stories = const <SiraEvent>[],
    this.hadith = const <HadithExcerpt>[],
    this.lessons = const <String>[],
    this.disputes = const <SiraParagraph>[],
    this.sources = const <RefCite>[],
  });

  /// Stable slug, used in routes and saved favourites.
  final String id;

  /// The name people know, e.g. «أبو بكر الصديق».
  final String name;
  final String fullName;
  final Gender gender;
  final String? kunya;
  final List<String> titles;
  final String? lineage;
  final SiraParagraph? birth;
  final SiraParagraph? death;
  final Set<CompanionCategory> categories;
  final bool featured;
  final String summary;

  /// How the companion is named at the start of a hadith they narrate
  /// (diacritics removed); used to check narrated hadith.
  final String? narratorMatch;
  final List<SiraSection> biography;
  final List<String> achievements;
  final List<Participation> battles;
  final List<SiraEvent> stories;
  final List<HadithExcerpt> hadith;
  final List<String> lessons;
  final List<SiraParagraph> disputes;
  final List<RefCite> sources;

  /// «رضي الله عنه» or «رضي الله عنها».
  String get honorific =>
      gender == Gender.female ? 'رضي الله عنها' : 'رضي الله عنه';
}

/// Everything the section shows, parsed and validated once.
class SiraCatalog {
  SiraCatalog({
    required this.references,
    required this.battlesIntro,
    required this.companionsIntro,
    required this.categories,
    required this.battles,
    required this.companions,
  }) : _battles = {for (final Battle b in battles) b.id: b},
       _companions = {for (final Companion c in companions) c.id: c};

  final Map<String, SiraReference> references;
  final List<SiraParagraph> battlesIntro;
  final List<SiraParagraph> companionsIntro;
  final List<CategoryInfo> categories;

  /// In chronological order.
  final List<Battle> battles;

  /// In the curated order of the source (caliphs first).
  final List<Companion> companions;

  final Map<String, Battle> _battles;
  final Map<String, Companion> _companions;

  Battle? battle(String id) => _battles[id];
  Companion? companion(String id) => _companions[id];

  CategoryInfo? categoryInfo(CompanionCategory category) {
    for (final CategoryInfo info in categories) {
      if (info.category == category) return info;
    }
    return null;
  }

  /// The companions with profiles who took part in [battle], in the order
  /// the battle lists them.
  List<Companion> companionsOf(Battle battle) => <Companion>[
    for (final String id in battle.companionIds) ?_companions[id],
  ];

  /// The battles [companion] took part in, chronologically.
  List<Battle> battlesOf(Companion companion) => <Battle>[
    for (final Battle b in battles)
      if (companion.battles.any((p) => p.battleId == b.id)) b,
  ];

  /// Hijri years that have at least one battle, ascending.
  List<int> get battleYears =>
      (battles.map((b) => b.hijri.year).toSet().toList()..sort());
}
