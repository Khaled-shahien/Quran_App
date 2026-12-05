import 'package:flutter/material.dart';
import 'package:sakina_app/l10n/localization.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/sakina_card.dart';
import '../../../../core/widgets/sakina_hero_app_bar.dart';
import '../../../../core/widgets/status_view.dart';
import '../../domain/entities/sira_entities.dart';
import '../../domain/entities/sira_item.dart';
import '../../domain/services/sira_text.dart';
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

class _ProfileView extends StatelessWidget {
  const _ProfileView({required this.catalog, required this.companion});

  final SiraCatalog catalog;
  final Companion companion;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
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
          child: _ProfileHeader(catalog: catalog, companion: companion),
        ),
        SliverToBoxAdapter(
          child: SiraBlock(
            title: l10n.siraProfileInfo,
            icon: Icons.badge_outlined,
            children: <Widget>[
              SiraFact(label: l10n.siraFullName, value: companion.fullName),
              if (companion.kunya case final String kunya)
                SiraFact(label: l10n.siraKunya, value: kunya),
              if (companion.titles.isNotEmpty)
                SiraFact(
                  label: l10n.siraTitles,
                  value: companion.titles.join(arabicComma),
                ),
              if (companion.lineage case final String lineage)
                SiraFact(label: l10n.siraLineage, value: lineage),
            ],
          ),
        ),
        if (companion.birth case final SiraParagraph birth)
          SliverToBoxAdapter(
            child: SiraBlock(
              title: l10n.siraBirth,
              icon: Icons.wb_twilight_rounded,
              children: <Widget>[
                SiraParagraphView(paragraph: birth, catalog: catalog),
              ],
            ),
          ),
        for (final SiraSection section in companion.biography)
          SliverToBoxAdapter(
            child: SiraBlock(
              title: section.title,
              icon: Icons.history_edu_outlined,
              children: <Widget>[
                for (final SiraParagraph p in section.paragraphs)
                  SiraParagraphView(paragraph: p, catalog: catalog),
              ],
            ),
          ),
        if (companion.achievements.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraBlock(
              title: l10n.siraAchievements,
              icon: Icons.workspace_premium_outlined,
              children: <Widget>[
                for (final String a in companion.achievements)
                  SiraBullet(text: a),
              ],
            ),
          ),
        if (companion.stories.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraBlock(
              title: l10n.siraStories,
              icon: Icons.auto_stories_outlined,
              children: <Widget>[
                for (final SiraEvent story in companion.stories)
                  _Story(story: story, catalog: catalog),
              ],
            ),
          ),
        if (battles.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraBlock(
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
            child: SiraBlock(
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
            child: SiraBlock(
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
            child: SiraBlock(
              title: l10n.siraDeath,
              icon: Icons.nights_stay_outlined,
              children: <Widget>[
                SiraParagraphView(paragraph: death, catalog: catalog),
              ],
            ),
          ),
        if (companion.lessons.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraBlock(
              title: l10n.siraLessons,
              icon: Icons.tips_and_updates_outlined,
              tone: SakinaCardTone.tinted,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.ms),
                  child: Text(
                    l10n.siraLessonsNote,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSecondary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
                for (final String lesson in companion.lessons)
                  SiraBullet(text: lesson, icon: Icons.check_rounded),
              ],
            ),
          ),
        if (companion.disputes.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraBlock(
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
            child: SiraBlock(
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

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.catalog, required this.companion});

  final SiraCatalog catalog;
  final Companion companion;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.page,
        AppSpacing.md,
        AppSpacing.page,
        0,
      ),
      child: SakinaCard(
        tone: SakinaCardTone.tinted,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                CompanionMedallion(companion: companion, size: 72),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Semantics(
                        header: true,
                        child: Text(
                          companion.name,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: scheme.onSecondary,
                          ),
                        ),
                      ),
                      Text(
                        companion.honorific,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              companion.summary,
              style: theme.textTheme.bodyLarge?.copyWith(
                height: 1.8,
                color: scheme.onSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final CompanionCategory c in CompanionCategory.values)
                  if (companion.categories.contains(c))
                    if (catalog.categoryInfo(c) case final CategoryInfo info)
                      Chip(
                        label: Text(info.title),
                        visualDensity: VisualDensity.compact,
                      ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Story extends StatelessWidget {
  const _Story({required this.story, required this.catalog});

  final SiraEvent story;
  final SiraCatalog catalog;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Semantics(
        header: true,
        child: Text(
          story.title,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
      const SizedBox(height: AppSpacing.xs),
      SiraParagraphView(paragraph: story.paragraph, catalog: catalog),
    ],
  );
}
