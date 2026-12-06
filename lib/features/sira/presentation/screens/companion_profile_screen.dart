import 'package:flutter/material.dart';
import 'package:sakina_app/l10n/localization.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/sakina_hero_app_bar.dart';
import '../../../../core/widgets/status_view.dart';
import '../../domain/entities/sira_entities.dart';
import '../../domain/entities/sira_item.dart';
import '../../domain/services/sira_text.dart';
import '../widgets/sira_infographic.dart';
import '../widgets/sira_widgets.dart';
import 'battles_screen.dart' show BattleCard;

/// One companion: profile, biography, achievements, stories, battles,
/// hadith they narrated or that speak of them, lessons and references.
class CompanionProfileScreen extends StatelessWidget {
  const CompanionProfileScreen({super.key, required this.companionId});

  final String companionId;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    return SiraCatalogGate(
      title: l10n.siraCompanionsTitle,
      builder: (context, catalog) {
        final Companion? companion = catalog.companion(companionId);
        if (companion == null) {
          return SakinaHeroScaffold(
            title: l10n.siraCompanionsTitle,
            slivers: <Widget>[
              SliverFillRemaining(
                hasScrollBody: false,
                child: StatusView.error(message: l10n.siraItemMissing),
              ),
            ],
          );
        }
        return _ProfileView(catalog: catalog, companion: companion);
      },
    );
  }
}

/// The text handed to the share sheet.
String companionShareText(
  BuildContext context,
  SiraCatalog catalog,
  Companion companion,
) {
  final l10n = l10nOf(context);
  return <String>[
    '${companion.name} (${companion.honorific})',
    if (companion.titles.isNotEmpty) companion.titles.join(arabicComma),
    companion.summary,
    if (companion.sources.isNotEmpty)
      '${l10n.siraSources}: ${citationsLine(catalog, companion.sources)}',
    l10n.siraShareFooter,
  ].join('\n\n');
}

class _ProfileView extends StatefulWidget {
  const _ProfileView({required this.catalog, required this.companion});

  final SiraCatalog catalog;
  final Companion companion;

  @override
  State<_ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<_ProfileView> {
  // The sections the life timeline moves to; kept across rebuilds.
  final GlobalKey _birthKey = GlobalKey();
  final GlobalKey _deathKey = GlobalKey();
  final GlobalKey _battlesKey = GlobalKey();
  final List<GlobalKey> _sectionKeys = <GlobalKey>[];

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final SiraCatalog catalog = widget.catalog;
    final Companion companion = widget.companion;
    final SiraItemKey item = SiraItemKey.companion(companion.id);
    final List<HadithExcerpt> narrated = <HadithExcerpt>[
      for (final HadithExcerpt h in companion.hadith)
        if (h.role == HadithRole.narrated) h,
    ];
    final List<HadithExcerpt> about = <HadithExcerpt>[
      for (final HadithExcerpt h in companion.hadith)
        if (h.role == HadithRole.about) h,
    ];
    final List<Battle> battles = catalog.battlesOf(companion);
    while (_sectionKeys.length < companion.biography.length) {
      _sectionKeys.add(GlobalKey());
    }
    final List<SiraStation> stations = <SiraStation>[
      if (companion.birth != null)
        SiraStation(
          icon: Icons.wb_twilight_rounded,
          title: l10n.siraBirth,
          target: _birthKey,
        ),
      for (int i = 0; i < companion.biography.length; i++)
        SiraStation(
          icon: _stationIcons[i % _stationIcons.length],
          title: companion.biography[i].title,
          target: _sectionKeys[i],
        ),
      if (battles.isNotEmpty)
        SiraStation(
          icon: Icons.flag_outlined,
          title: l10n.siraRelatedBattles,
          target: _battlesKey,
        ),
      if (companion.death != null)
        SiraStation(
          icon: Icons.nights_stay_outlined,
          title: l10n.siraDeath,
          target: _deathKey,
        ),
    ];
    final SiraSectionCounter section = SiraSectionCounter();
    return SiraReadingScaffold(
      key: ValueKey<String>(companion.id),
      title: companion.name,
      item: item,
      actions: <Widget>[
        SiraFavoriteButton(item: item),
        SiraShareButton(text: companionShareText(context, catalog, companion)),
      ],
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: SiraPosterHeader(
            emblem: CompanionMedallion(companion: companion, size: 88),
            title: companion.name,
            subtitle: companion.honorific,
            ribbon: companion.titles.isEmpty
                ? null
                : companion.titles.join(arabicComma),
            summary: companion.summary,
            footer: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final CompanionCategory c in CompanionCategory.values)
                  if (companion.categories.contains(c))
                    if (catalog.categoryInfo(c) case final CategoryInfo info)
                      Chip(
                        avatar: const Icon(Icons.bookmark_outline, size: 16),
                        label: Text(info.title),
                        visualDensity: VisualDensity.compact,
                      ),
              ],
            ),
          ),
        ),
        if (stations.length > 1)
          SliverToBoxAdapter(
            child: SiraLifeTimeline(
              title: companion.gender == Gender.female
                  ? l10n.siraLifeTimelineShe
                  : l10n.siraLifeTimelineHe,
              stations: stations,
            ),
          ),
        SliverToBoxAdapter(
          child: SiraInfoSection(
            number: section.next(),
            title: l10n.siraIdentityCard,
            icon: Icons.badge_outlined,
            children: <Widget>[
              SiraFactGrid(
                facts: <SiraFactTile>[
                  SiraFactTile(
                    icon: Icons.badge_outlined,
                    label: l10n.siraFullName,
                    value: companion.fullName,
                    wide: true,
                  ),
                  if (companion.kunya case final String kunya)
                    SiraFactTile(
                      icon: Icons.label_outline_rounded,
                      label: l10n.siraKunya,
                      value: kunya,
                    ),
                  if (companion.titles.isNotEmpty)
                    SiraFactTile(
                      icon: Icons.workspace_premium_outlined,
                      label: l10n.siraTitles,
                      value: companion.titles.join(arabicComma),
                      wide: true,
                    ),
                  if (companion.lineage case final String lineage)
                    SiraFactTile(
                      icon: Icons.account_tree_outlined,
                      label: l10n.siraLineage,
                      value: lineage,
                      wide: true,
                    ),
                ],
              ),
            ],
          ),
        ),
        if (companion.birth case final SiraParagraph birth)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              key: _birthKey,
              number: section.next(),
              title: l10n.siraBirth,
              icon: Icons.wb_twilight_rounded,
              children: <Widget>[
                SiraParagraphView(paragraph: birth, catalog: catalog),
              ],
            ),
          ),
        for (int i = 0; i < companion.biography.length; i++)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              key: _sectionKeys[i],
              number: section.next(),
              title: companion.biography[i].title,
              icon: _stationIcons[i % _stationIcons.length],
              children: <Widget>[
                for (final SiraParagraph p in companion.biography[i].paragraphs)
                  SiraParagraphView(paragraph: p, catalog: catalog),
              ],
            ),
          ),
        if (companion.achievements.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: section.next(),
              title: l10n.siraAchievements,
              icon: Icons.workspace_premium_outlined,
              children: <Widget>[
                SiraNumberedList(items: companion.achievements),
              ],
            ),
          ),
        if (companion.stories.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: section.next(),
              title: l10n.siraStories,
              icon: Icons.auto_stories_outlined,
              children: <Widget>[
                for (int i = 0; i < companion.stories.length; i++)
                  SiraTimelineStep(
                    number: i + 1,
                    title: companion.stories[i].title,
                    last: i == companion.stories.length - 1,
                    child: SiraParagraphView(
                      paragraph: companion.stories[i].paragraph,
                      catalog: catalog,
                    ),
                  ),
              ],
            ),
          ),
        if (battles.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              key: _battlesKey,
              number: section.next(),
              title: l10n.siraRelatedBattles,
              icon: Icons.flag_outlined,
              children: <Widget>[
                for (final Battle b in battles)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: BattleCard(
                      battle: b,
                      role: companion.battles
                          .firstWhere((p) => p.battleId == b.id)
                          .role,
                    ),
                  ),
              ],
            ),
          ),
        if (narrated.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: section.next(),
              title: l10n.siraHadithNarratedBy(companion.name),
              icon: Icons.record_voice_over_outlined,
              children: <Widget>[
                for (final HadithExcerpt h in narrated)
                  HadithExcerptView(excerpt: h),
              ],
            ),
          ),
        if (about.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: section.next(),
              title: l10n.siraHadithAbout(companion.name),
              icon: Icons.format_quote_rounded,
              children: <Widget>[
                for (final HadithExcerpt h in about)
                  HadithExcerptView(excerpt: h),
              ],
            ),
          ),
        if (companion.death case final SiraParagraph death)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              key: _deathKey,
              number: section.next(),
              title: l10n.siraDeath,
              icon: Icons.nights_stay_outlined,
              children: <Widget>[
                SiraParagraphView(paragraph: death, catalog: catalog),
              ],
            ),
          ),
        if (companion.lessons.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: section.next(),
              title: l10n.siraLessons,
              icon: Icons.tips_and_updates_outlined,
              children: <Widget>[SiraLessonStrips(lessons: companion.lessons)],
            ),
          ),
        if (companion.disputes.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: section.next(),
              title: l10n.siraDisputes,
              icon: Icons.balance_rounded,
              children: <Widget>[
                for (final SiraParagraph p in companion.disputes)
                  SiraParagraphView(paragraph: p, catalog: catalog),
              ],
            ),
          ),
        if (companion.sources.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: null,
              title: l10n.siraSources,
              icon: Icons.auto_stories_outlined,
              children: <Widget>[
                SiraSourcesList(cites: companion.sources, catalog: catalog),
              ],
            ),
          ),
        const SliverToBoxAdapter(child: SiraContentNotice()),
      ],
    );
  }
}

/// Marks for the biography sections, in turn.
const List<IconData> _stationIcons = <IconData>[
  Icons.mosque_outlined,
  Icons.route_outlined,
  Icons.auto_stories_outlined,
  Icons.star_outline_rounded,
  Icons.light_mode_outlined,
];
