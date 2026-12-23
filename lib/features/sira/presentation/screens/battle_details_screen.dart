import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sakina_app/l10n/localization.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/sakina_hero_app_bar.dart';
import '../../../../core/widgets/status_view.dart';
import '../../domain/entities/sira_entities.dart';
import '../../domain/entities/sira_item.dart';
import '../../domain/services/sira_text.dart';
import '../widgets/sira_infographic.dart';
import '../widgets/sira_widgets.dart';

/// One battle: key facts, background, timeline, figures, outcome, verses
/// and hadith, lessons, disagreements and sources.
class BattleDetailsScreen extends StatelessWidget {
  const BattleDetailsScreen({super.key, required this.battleId});

  final String battleId;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    return SiraCatalogGate(
      title: l10n.siraBattlesTitle,
      builder: (context, catalog) {
        final Battle? battle = catalog.battle(battleId);
        if (battle == null) {
          return SakinaHeroScaffold(
            title: l10n.siraBattlesTitle,
            slivers: <Widget>[
              SliverFillRemaining(
                hasScrollBody: false,
                child: StatusView.error(message: l10n.siraItemMissing),
              ),
            ],
          );
        }
        return _BattleView(catalog: catalog, battle: battle);
      },
    );
  }
}

/// The text handed to the share sheet.
String battleShareText(
  BuildContext context,
  SiraCatalog catalog,
  Battle battle,
) {
  final l10n = l10nOf(context);
  return <String>[
    '${battle.name} (${battle.hijri.label})',
    battle.summary,
    if (battle.sources.isNotEmpty)
      '${l10n.siraSources}: ${citationsLine(catalog, battle.sources)}',
    l10n.siraShareFooter,
  ].join('\n\n');
}

class _BattleView extends StatelessWidget {
  const _BattleView({required this.catalog, required this.battle});

  final SiraCatalog catalog;
  final Battle battle;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final SiraItemKey item = SiraItemKey.battle(battle.id);
    final int index = catalog.battles.indexOf(battle);
    final Battle? previous = index > 0 ? catalog.battles[index - 1] : null;
    final Battle? next = index < catalog.battles.length - 1
        ? catalog.battles[index + 1]
        : null;
    final bool ghazwa = battle.kind == BattleKind.ghazwa;
    final bool hasForces =
        battle.forces != null ||
        battle.stats.any((s) => s.kind == StatKind.army);
    final SiraSectionCounter section = SiraSectionCounter();
    return SiraReadingScaffold(
      key: ValueKey<String>(battle.id),
      title: battle.name,
      item: item,
      actions: <Widget>[
        SiraFavoriteButton(item: item),
        SiraShareButton(text: battleShareText(context, catalog, battle)),
      ],
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: SiraPosterHeader(
            emblem: BattleMedallion(motif: battle.motif, size: 88),
            title: battle.name,
            summary: battle.summary,
            chips: <SiraInfoChip>[
              SiraInfoChip(
                icon: ghazwa ? Icons.star_rounded : Icons.outlined_flag_rounded,
                label: ghazwa ? l10n.siraKindGhazwa : l10n.siraKindSariyya,
              ),
              SiraInfoChip(
                icon: Icons.calendar_month_outlined,
                label: battle.hijri.label,
              ),
              SiraInfoChip(
                icon: Icons.place_outlined,
                label: battle.locationName,
              ),
            ],
          ),
        ),
        if (battle.altNames.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraDidYouKnow(
              text: l10n.siraAltNames(battle.altNames.join(arabicComma)),
            ),
          ),
        SliverToBoxAdapter(
          child: SiraInfoSection(
            number: section.next(),
            title: l10n.siraBasicInfo,
            icon: Icons.info_outline_rounded,
            children: <Widget>[
              SiraFactGrid(
                facts: <SiraFactTile>[
                  SiraFactTile(
                    icon: ghazwa
                        ? Icons.star_rounded
                        : Icons.outlined_flag_rounded,
                    label: l10n.siraFactKind,
                    value: ghazwa
                        ? l10n.siraKindGhazwaLong
                        : l10n.siraKindSariyyaLong,
                  ),
                  SiraFactTile(
                    icon: Icons.calendar_month_outlined,
                    label: l10n.siraFactDate,
                    value: battle.hijri.label,
                  ),
                  if (battle.gregorian case final String gregorian)
                    SiraFactTile(
                      icon: Icons.event_outlined,
                      label: l10n.siraFactGregorian,
                      value: gregorian,
                    ),
                  SiraFactTile(
                    icon: Icons.place_outlined,
                    label: l10n.siraFactLocation,
                    wide: true,
                    value: <String>[
                      battle.locationName,
                      ?battle.locationNote,
                    ].join(arabicComma),
                  ),
                  SiraFactTile(
                    icon: Icons.hourglass_bottom_rounded,
                    label: l10n.siraFactPeriod,
                    value: battle.period,
                    wide: true,
                  ),
                  if (battle.enemy case final String enemy)
                    SiraFactTile(
                      icon: Icons.flag_outlined,
                      label: l10n.siraFactEnemy,
                      value: enemy,
                    ),
                ],
              ),
            ],
          ),
        ),
        if (hasForces)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: section.next(),
              title: l10n.siraForcesTitle,
              icon: Icons.shield_outlined,
              children: <Widget>[SiraForcesPanel(battle: battle)],
            ),
          ),
        SliverToBoxAdapter(
          child: SiraInfoSection(
            number: section.next(),
            title: l10n.siraBackground,
            icon: Icons.history_edu_outlined,
            children: <Widget>[
              for (final SiraParagraph p in battle.background)
                SiraParagraphView(paragraph: p, catalog: catalog),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: SiraInfoSection(
            number: section.next(),
            title: l10n.siraTimeline,
            icon: Icons.timeline_rounded,
            children: <Widget>[
              for (int i = 0; i < battle.events.length; i++)
                SiraTimelineStep(
                  number: i + 1,
                  title: battle.events[i].title,
                  last: i == battle.events.length - 1,
                  child: SiraParagraphView(
                    paragraph: battle.events[i].paragraph,
                    catalog: catalog,
                  ),
                ),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: SiraInfoSection(
            number: section.next(),
            title: l10n.siraOutcome,
            icon: Icons.flag_circle_outlined,
            children: <Widget>[
              if (SiraTollGrid.has(battle)) ...<Widget>[
                SiraTollGrid(battle: battle),
                const SizedBox(height: AppSpacing.md),
              ],
              for (final SiraParagraph p in battle.outcome)
                SiraParagraphView(paragraph: p, catalog: catalog),
            ],
          ),
        ),
        if (battle.figures.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: section.next(),
              title: l10n.siraFigures,
              icon: Icons.groups_2_outlined,
              children: <Widget>[
                for (final BattleFigure figure in battle.figures)
                  _FigureTile(figure: figure, catalog: catalog),
              ],
            ),
          ),
        if (battle.quran.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: section.next(),
              title: l10n.siraQuran,
              icon: Icons.menu_book_outlined,
              children: <Widget>[
                for (final QuranExcerpt q in battle.quran)
                  SiraScrollFrame(child: QuranExcerptView(excerpt: q)),
              ],
            ),
          ),
        if (battle.hadith.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: section.next(),
              title: l10n.siraHadith,
              icon: Icons.format_quote_rounded,
              children: <Widget>[
                for (final HadithExcerpt h in battle.hadith)
                  HadithExcerptView(excerpt: h),
              ],
            ),
          ),
        if (battle.lessons.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: section.next(),
              title: l10n.siraLessons,
              icon: Icons.tips_and_updates_outlined,
              children: <Widget>[SiraLessonStrips(lessons: battle.lessons)],
            ),
          ),
        if (battle.disputes.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: section.next(),
              title: l10n.siraDisputes,
              icon: Icons.balance_rounded,
              children: <Widget>[
                for (final SiraParagraph p in battle.disputes)
                  SiraParagraphView(paragraph: p, catalog: catalog),
              ],
            ),
          ),
        if (battle.sources.isNotEmpty)
          SliverToBoxAdapter(
            child: SiraInfoSection(
              number: null,
              title: l10n.siraSources,
              icon: Icons.auto_stories_outlined,
              children: <Widget>[
                SiraSourcesList(cites: battle.sources, catalog: catalog),
              ],
            ),
          ),
        SliverToBoxAdapter(
          child: _PrevNext(previous: previous, next: next),
        ),
        const SliverToBoxAdapter(child: SiraContentNotice()),
      ],
    );
  }
}

/// A figure of the battle; those with a profile open it.
class _FigureTile extends StatelessWidget {
  const _FigureTile({required this.figure, required this.catalog});

  final BattleFigure figure;
  final SiraCatalog catalog;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Companion? companion = figure.companionId == null
        ? null
        : catalog.companion(figure.companionId!);
    final String name = companion?.name ?? figure.name ?? '';
    final Widget body = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (companion != null)
          CompanionMedallion(companion: companion, size: 40)
        else
          ExcludeSemantics(
            child: SizedBox.square(
              dimension: 40,
              child: Icon(
                Icons.label_outline_rounded,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(width: AppSpacing.ms),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                name,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: companion == null ? null : scheme.primary,
                ),
              ),
              Text(figure.role, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
        if (companion != null)
          const ExcludeSemantics(child: Icon(Icons.chevron_right_rounded)),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: companion == null
          ? MergeSemantics(child: body)
          : Semantics(
              button: true,
              link: true,
              label: '$name$arabicComma${figure.role}',
              excludeSemantics: true,
              child: InkWell(
                borderRadius: AppRadius.controls,
                onTap: () =>
                    context.push(SiraItemKey.companion(companion.id).location),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: body,
                  ),
                ),
              ),
            ),
    );
  }
}

/// Moves to the battle before or after this one.
class _PrevNext extends StatelessWidget {
  const _PrevNext({required this.previous, required this.next});

  final Battle? previous;
  final Battle? next;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.page,
        AppSpacing.md,
        AppSpacing.page,
        0,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: <Widget>[
          if (previous case final Battle b)
            OutlinedButton.icon(
              onPressed: () =>
                  context.pushReplacement(SiraItemKey.battle(b.id).location),
              icon: const Icon(Icons.arrow_back_rounded),
              label: Text(l10n.siraPreviousBattle(b.name)),
            ),
          if (next case final Battle b)
            OutlinedButton.icon(
              onPressed: () =>
                  context.pushReplacement(SiraItemKey.battle(b.id).location),
              icon: const Icon(Icons.arrow_forward_rounded),
              iconAlignment: IconAlignment.end,
              label: Text(l10n.siraNextBattle(b.name)),
            ),
        ],
      ),
    );
  }
}
