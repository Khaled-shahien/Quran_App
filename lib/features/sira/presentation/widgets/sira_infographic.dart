import 'package:flutter/material.dart';
import 'package:sakina_app/l10n/localization.dart';

import '../../../../core/accessibility/digit_style.dart';
import '../../../../core/theme/app_design.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/geometric_pattern.dart';
import '../../../../core/widgets/sakina_card.dart';
import '../../domain/entities/sira_entities.dart';
import 'sira_widgets.dart';

/// The infographic language of the Sira detail pages: a poster header,
/// numbered ribbon sections, big figures, a numbered timeline and coloured
/// lesson strips. Everything takes its colours from the active design, so
/// the three designs and dark mode keep working, and no drawing shows a
/// person.

/// Whether two tiles fit side by side: wide enough and text not enlarged
/// past the point where half a phone width would squeeze it.
bool siraTwoColumns(BuildContext context, double width) =>
    width >= 340 && MediaQuery.textScalerOf(context).scale(1) <= 1.3;

/// [tiles] two to a row with equal heights where [two] allows, else one
/// per row; an odd last tile takes the whole row.
Widget siraPairedRows(List<Widget> tiles, {required bool two}) {
  const double gap = AppSpacing.sm;
  if (!two) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < tiles.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: gap),
          tiles[i],
        ],
      ],
    );
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      for (int i = 0; i < tiles.length; i += 2) ...<Widget>[
        if (i > 0) const SizedBox(height: gap),
        if (i + 1 < tiles.length)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: tiles[i]),
                const SizedBox(width: gap),
                Expanded(child: tiles[i + 1]),
              ],
            ),
          )
        else
          tiles[i],
      ],
    ],
  );
}

/// A colour and the colour that reads on it, both from the design.
class SiraTone {
  const SiraTone(this.color, this.onColor);

  final Color color;
  final Color onColor;

  /// The strip colours used in turn by lists such as lessons.
  static List<SiraTone> cycle(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final SakinaDecor decor = SakinaDecor.of(context);
    return <SiraTone>[
      SiraTone(scheme.primary, scheme.onPrimary),
      SiraTone(decor.success, decor.card),
      SiraTone(decor.accent, decor.onAccent),
      SiraTone(decor.warning, decor.card),
      // The hero's lighter end: clear on light and dark pages alike.
      SiraTone(decor.heroColors.first, decor.onFeature),
    ];
  }
}

/// The poster at the top of a detail page: an emblem over the design's
/// pattern, the name in large calligraphic type, an ornament, an optional
/// ribbon (titles), info chips and the summary.
class SiraPosterHeader extends StatelessWidget {
  const SiraPosterHeader({
    super.key,
    required this.emblem,
    required this.title,
    required this.summary,
    this.overline,
    this.subtitle,
    this.ribbon,
    this.chips = const <SiraInfoChip>[],
    this.footer,
  });

  final Widget emblem;
  final String title;
  final String summary;

  /// Above the title, e.g. the غزوة / سرية badge.
  final Widget? overline;

  /// Under the title, e.g. «رضي الله عنه».
  final String? subtitle;

  /// A banner under the ornament, e.g. the companion's titles.
  final String? ribbon;
  final List<SiraInfoChip> chips;

  /// Under the summary, e.g. category chips.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SakinaDecor decor = SakinaDecor.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.page,
        AppSpacing.md,
        AppSpacing.page,
        0,
      ),
      child: ClipRRect(
        borderRadius: AppRadius.hero,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: decor.card,
            border: Border.all(color: decor.accent.withValues(alpha: 0.6)),
            borderRadius: AppRadius.hero,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: decor.heroColors,
                  ),
                ),
                child: Stack(
                  // The band's full width reaches the column, which centres
                  // the emblem and the title in it.
                  fit: StackFit.passthrough,
                  children: <Widget>[
                    Positioned.fill(
                      child: GeometricPattern(
                        pattern: decor.pattern,
                        color: decor.onFeature.withValues(alpha: 0.10),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.md,
                      ),
                      child: Column(
                        children: <Widget>[
                          emblem,
                          if (overline case final Widget o) ...<Widget>[
                            const SizedBox(height: AppSpacing.sm),
                            o,
                          ],
                          const SizedBox(height: AppSpacing.xs),
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              textAlign: TextAlign.center,
                              style: AppTypography.script.copyWith(
                                fontSize: 34,
                                height: 1.5,
                                color: decor.onFeature,
                              ),
                            ),
                          ),
                          if (subtitle case final String s)
                            Text(
                              s,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: decor.onFeatureMuted,
                              ),
                            ),
                          const SizedBox(height: AppSpacing.sm),
                          SiraOrnament(color: decor.accent),
                          if (ribbon case final String r) ...<Widget>[
                            const SizedBox(height: AppSpacing.ms),
                            _Ribbon(text: r),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (chips.isNotEmpty) ...<Widget>[
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: chips,
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    Text(
                      summary,
                      style: theme.textTheme.bodyLarge?.copyWith(height: 1.9),
                    ),
                    if (footer case final Widget f) ...<Widget>[
                      const SizedBox(height: AppSpacing.ms),
                      f,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A line, a diamond and a line: the divider under a poster title.
class SiraOrnament extends StatelessWidget {
  const SiraOrnament({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    // Solid next to the diamond, fading towards the outer end.
    Widget line(AlignmentDirectional outer) => Expanded(
      child: Container(
        height: 1.5,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: outer,
            end: AlignmentDirectional(-outer.start, 0),
            colors: <Color>[color.withValues(alpha: 0), color],
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: SizedBox(
        width: 220,
        child: Row(
          children: <Widget>[
            line(AlignmentDirectional.centerStart),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Transform.rotate(
                angle: 0.785398,
                child: Container(width: 9, height: 9, color: color),
              ),
            ),
            line(AlignmentDirectional.centerEnd),
          ],
        ),
      ),
    );
  }
}

class _Ribbon extends StatelessWidget {
  const _Ribbon({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final SakinaDecor decor = SakinaDecor.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: decor.accent,
        borderRadius: AppRadius.pill,
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w800,
          color: decor.onAccent,
        ),
      ),
    );
  }
}

/// A pill with an icon and a short fact, under a poster title.
class SiraInfoChip extends StatelessWidget {
  const SiraInfoChip({super.key, required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final SakinaDecor decor = SakinaDecor.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.ms,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.secondary,
        borderRadius: AppRadius.pill,
        border: Border.all(color: decor.accent.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ExcludeSemantics(child: Icon(icon, size: 16, color: scheme.primary)),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              context.digits(label),
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: scheme.onSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A numbered section: a ribbon with its number and title, then a card.
class SiraInfoSection extends StatelessWidget {
  const SiraInfoSection({
    super.key,
    required this.number,
    required this.title,
    required this.icon,
    required this.children,
    this.tone = SakinaCardTone.plain,
  });

  /// Null for an unnumbered section, such as the sources.
  final int? number;
  final String title;
  final IconData icon;
  final List<Widget> children;
  final SakinaCardTone tone;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SakinaDecor decor = SakinaDecor.of(context);
    final String? digits = number == null ? null : context.digits(number!);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.page,
        AppSpacing.lg,
        AppSpacing.page,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            label: digits == null
                ? title
                : l10nOf(context).siraSectionLabel(digits, title),
            excludeSemantics: true,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xs,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                // The poster's colours, so ribbons stay deep in dark mode.
                gradient: LinearGradient(
                  begin: AlignmentDirectional.centerStart,
                  end: AlignmentDirectional.centerEnd,
                  colors: decor.heroColors,
                ),
                borderRadius: AppRadius.pill,
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: decor.accent,
                      border: Border.all(color: decor.card, width: 2),
                    ),
                    child: digits == null
                        ? Icon(icon, size: 20, color: decor.onAccent)
                        : Text(
                            digits,
                            textScaler: TextScaler.noScaling,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: decor.onAccent,
                            ),
                          ),
                  ),
                  const SizedBox(width: AppSpacing.ms),
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: decor.onFeature,
                      ),
                    ),
                  ),
                  if (digits != null) ...<Widget>[
                    const SizedBox(width: AppSpacing.sm),
                    Icon(icon, size: 22, color: decor.onFeatureMuted),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SakinaCard(
            tone: tone,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// Numbers the sections of a page in the order they are shown.
class SiraSectionCounter {
  int _next = 0;

  int next() => ++_next;
}

/// One fact in a tile grid: an icon, a label and a value.
class SiraFactTile {
  const SiraFactTile({
    required this.icon,
    required this.label,
    required this.value,
    this.wide = false,
  });

  final IconData icon;
  final String label;
  final String value;

  /// A long value that takes a whole row, after the paired tiles.
  final bool wide;
}

/// Facts as tiles, two to a row where they fit.
class SiraFactGrid extends StatelessWidget {
  const SiraFactGrid({super.key, required this.facts});

  final List<SiraFactTile> facts;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final SakinaDecor decor = SakinaDecor.of(context);
    Widget tile(SiraFactTile f) => MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.ms),
        decoration: BoxDecoration(
          color: scheme.secondary,
          borderRadius: AppRadius.controls,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ExcludeSemantics(
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: decor.card,
                  shape: BoxShape.circle,
                ),
                child: Icon(f.icon, size: 18, color: scheme.primary),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    f.label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSecondary.withValues(alpha: 0.85),
                    ),
                  ),
                  Text(
                    context.digits(f.value),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          siraPairedRows(<Widget>[
            for (final SiraFactTile f in facts)
              if (!f.wide) tile(f),
          ], two: siraTwoColumns(context, constraints.maxWidth)),
          for (final SiraFactTile f in facts)
            if (f.wide) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              tile(f),
            ],
        ],
      ),
    );
  }
}

/// The label of a figure, naming the enemy where the battle does.
String siraStatLabel(BuildContext context, BattleStat stat, String? enemy) {
  final l10n = l10nOf(context);
  return switch (stat.kind) {
    StatKind.army =>
      stat.side == StatSide.muslims
          ? l10n.siraArmyMuslims
          : enemy == null
          ? l10n.siraArmyEnemy
          : l10n.siraArmyOf(enemy),
    StatKind.horses => l10n.siraStatHorses,
    StatKind.camels => l10n.siraStatCamels,
    StatKind.martyrs => l10n.siraStatMartyrs,
    StatKind.killed =>
      enemy == null ? l10n.siraStatKilled : l10n.siraStatKilledOf(enemy),
    StatKind.captives =>
      enemy == null ? l10n.siraStatCaptives : l10n.siraStatCaptivesOf(enemy),
  };
}

/// «قرابة» or «أكثر من», or null for an exact figure.
String? siraQualifier(BuildContext context, StatQualifier q) {
  final l10n = l10nOf(context);
  return switch (q) {
    StatQualifier.exact => null,
    StatQualifier.about => l10n.siraQualifierAbout,
    StatQualifier.over => l10n.siraQualifierOver,
  };
}

/// The mark drawn for a figure. Animals and objects only.
Widget siraStatMark(StatKind kind, {required double size, Color? color}) =>
    switch (kind) {
      // Colour pictographs: Material has no horse or camel.
      StatKind.horses => Text(
        '\u{1F40E}',
        textScaler: TextScaler.noScaling,
        style: TextStyle(fontSize: size, height: 1.1),
      ),
      StatKind.camels => Text(
        '\u{1F42A}',
        textScaler: TextScaler.noScaling,
        style: TextStyle(fontSize: size, height: 1.1),
      ),
      StatKind.army => Icon(Icons.shield_outlined, size: size, color: color),
      StatKind.martyrs => Icon(Icons.spa_outlined, size: size, color: color),
      StatKind.killed => Icon(Icons.cancel_outlined, size: size, color: color),
      StatKind.captives => Icon(Icons.link_rounded, size: size, color: color),
    };

/// The two armies side by side (stacked where narrow): a big figure on a
/// plaque, horses and camels under it, and the words each figure was
/// read from.
class SiraForcesPanel extends StatelessWidget {
  const SiraForcesPanel({super.key, required this.battle});

  final Battle battle;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final String? enemyName = battle.enemy;
    final Widget muslims = _ArmyColumn(
      label: l10n.siraArmyMuslims,
      army: battle.stat(StatKind.army, StatSide.muslims),
      text: battle.forces?.muslims,
      extras: <BattleStat>[
        ?battle.stat(StatKind.horses, StatSide.muslims),
        ?battle.stat(StatKind.camels, StatSide.muslims),
      ],
      primary: true,
    );
    final Widget enemy = _ArmyColumn(
      label: enemyName == null
          ? l10n.siraArmyEnemy
          : l10n.siraArmyOf(enemyName),
      army: battle.stat(StatKind.army, StatSide.enemy),
      text: battle.forces?.enemy,
      extras: <BattleStat>[
        ?battle.stat(StatKind.horses, StatSide.enemy),
        ?battle.stat(StatKind.camels, StatSide.enemy),
      ],
      primary: false,
    );
    final bool hasEnemy =
        battle.forces?.enemy != null ||
        battle.stat(StatKind.army, StatSide.enemy) != null;
    if (!hasEnemy) return muslims;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (siraTwoColumns(context, constraints.maxWidth)) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: muslims),
                const _VersusMark(),
                Expanded(child: enemy),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[muslims, const _VersusMark(), enemy],
        );
      },
    );
  }
}

class _VersusMark extends StatelessWidget {
  const _VersusMark();

  @override
  Widget build(BuildContext context) {
    final SakinaDecor decor = SakinaDecor.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: decor.accent,
          ),
          child: Text(
            l10nOf(context).siraVersus,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: decor.onAccent,
            ),
          ),
        ),
      ),
    );
  }
}

class _ArmyColumn extends StatelessWidget {
  const _ArmyColumn({
    required this.label,
    required this.army,
    required this.text,
    required this.extras,
    required this.primary,
  });

  final String label;
  final BattleStat? army;

  /// The forces line of the text, shown when no figure was read from it.
  final String? text;
  final List<BattleStat> extras;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final SakinaDecor decor = SakinaDecor.of(context);
    final Color plate = primary ? scheme.primary : decor.heroColors.first;
    final Color onPlate = primary ? scheme.onPrimary : decor.onFeature;
    final BattleStat? stat = army;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        ExcludeSemantics(
          child: Row(
            children: <Widget>[
              Expanded(child: Divider(color: decor.accent, thickness: 2)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: Icon(Icons.shield_outlined, size: 20, color: plate),
              ),
              Expanded(child: Divider(color: decor.accent, thickness: 2)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.ms,
          ),
          decoration: BoxDecoration(
            color: plate,
            borderRadius: AppRadius.controls,
          ),
          child: stat == null
              ? Text(
                  context.digits(text ?? ''),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: onPlate,
                  ),
                )
              : _BigFigure(stat: stat, color: onPlate),
        ),
        if (extras.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final BattleStat e in extras) _SmallFigure(stat: e),
            ],
          ),
        ],
        if (stat != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _StatWords(stat: stat, fullText: text),
        ],
      ],
    );
  }
}

/// The qualifier and the number, large.
class _BigFigure extends StatelessWidget {
  const _BigFigure({required this.stat, required this.color});

  final BattleStat stat;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String? qualifier = siraQualifier(context, stat.qualifier);
    final String number = context.digits(stat.value);
    return Semantics(
      label: <String>[?qualifier, number].join(' '),
      excludeSemantics: true,
      child: Column(
        children: <Widget>[
          if (qualifier != null)
            Text(
              qualifier,
              style: theme.textTheme.labelMedium?.copyWith(
                color: color.withValues(alpha: 0.85),
                fontWeight: FontWeight.w700,
              ),
            ),
          Text(
            number,
            style: AppTypography.numeral.copyWith(fontSize: 34, color: color),
          ),
        ],
      ),
    );
  }
}

class _SmallFigure extends StatelessWidget {
  const _SmallFigure({required this.stat});

  final BattleStat stat;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String? qualifier = siraQualifier(context, stat.qualifier);
    final String label = siraStatLabel(context, stat, null);
    return Tooltip(
      message: l10nOf(context).siraStatQuote(stat.quote),
      child: Semantics(
        label: <String>[
          label,
          ?qualifier,
          context.digits(stat.value),
        ].join(' '),
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              siraStatMark(stat.kind, size: 26),
              const SizedBox(width: AppSpacing.xs),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    <String>[?qualifier, context.digits(stat.value)].join(' '),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(label, style: theme.textTheme.labelSmall),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The words a figure was read from, and its evidence mark.
class _StatWords extends StatelessWidget {
  const _StatWords({required this.stat, this.fullText});

  final BattleStat stat;

  /// The whole forces line, shown when it says more than the quote.
  final String? fullText;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String words = fullText ?? stat.detail ?? stat.quote;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (stat.status != EvidenceStatus.established) ...<Widget>[
          Center(child: EvidenceBadge(status: stat.status)),
          const SizedBox(height: AppSpacing.xs),
        ],
        Text(
          l10nOf(context).siraStatQuote(words),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.6,
          ),
        ),
      ],
    );
  }
}

/// The outcome figures as tiles: martyrs, killed and captives.
class SiraTollGrid extends StatelessWidget {
  const SiraTollGrid({super.key, required this.battle});

  static const List<StatKind> kinds = <StatKind>[
    StatKind.martyrs,
    StatKind.killed,
    StatKind.captives,
  ];

  final Battle battle;

  /// Whether [battle] has any figure this grid shows.
  static bool has(Battle battle) =>
      battle.stats.any((s) => kinds.contains(s.kind));

  @override
  Widget build(BuildContext context) {
    final List<SiraTone> tones = SiraTone.cycle(context);
    List<Widget> tiles(StatSide side) => <Widget>[
      for (final StatKind k in kinds)
        if (battle.stat(k, side) case final BattleStat stat)
          _TollTile(
            stat: stat,
            enemy: battle.enemy,
            tone: side == StatSide.muslims
                ? tones[1]
                : tones[k == StatKind.killed ? 3 : 0],
          ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool two = siraTwoColumns(context, constraints.maxWidth);
        final List<Widget> ours = tiles(StatSide.muslims);
        final List<Widget> theirs = tiles(StatSide.enemy);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (ours.isNotEmpty) siraPairedRows(ours, two: two),
            if (ours.isNotEmpty && theirs.isNotEmpty)
              const SizedBox(height: AppSpacing.sm),
            if (theirs.isNotEmpty) siraPairedRows(theirs, two: two),
          ],
        );
      },
    );
  }
}

class _TollTile extends StatelessWidget {
  const _TollTile({
    required this.stat,
    required this.enemy,
    required this.tone,
  });

  final BattleStat stat;
  final String? enemy;
  final SiraTone tone;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String label = siraStatLabel(context, stat, enemy);
    final String? qualifier = siraQualifier(context, stat.qualifier);
    final String number = context.digits(stat.value);
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.ms),
        decoration: BoxDecoration(
          color: tone.color.withValues(alpha: 0.10),
          borderRadius: AppRadius.controls,
          border: Border.all(color: tone.color.withValues(alpha: 0.45)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                ExcludeSemantics(
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: tone.color,
                    ),
                    child: Center(
                      child: siraStatMark(
                        stat.kind,
                        size: 20,
                        color: tone.onColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              <String>[?qualifier, number].join(' '),
              textAlign: TextAlign.center,
              style: AppTypography.numeral.copyWith(
                fontSize: 32,
                color: scheme.onSurface,
              ),
            ),
            if (stat.detail case final String d)
              Text(
                d,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A numbered step on a vertical rail.
class SiraTimelineStep extends StatelessWidget {
  const SiraTimelineStep({
    super.key,
    required this.number,
    required this.title,
    required this.child,
    required this.last,
  });

  final int number;
  final String title;
  final Widget child;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final SakinaDecor decor = SakinaDecor.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ExcludeSemantics(
            child: SizedBox(
              width: 40,
              child: Column(
                children: <Widget>[
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scheme.primary,
                      border: Border.all(color: decor.accent, width: 2.5),
                    ),
                    child: Text(
                      context.digits(number),
                      textScaler: TextScaler.noScaling,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: scheme.onPrimary,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (!last)
                    Expanded(
                      child: Container(
                        width: 3,
                        margin: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xxs,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.pill,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              decor.accent,
                              decor.accent.withValues(alpha: 0.25),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : AppSpacing.md),
              child: Container(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.ms,
                  AppSpacing.sm,
                  AppSpacing.ms,
                  0,
                ),
                decoration: BoxDecoration(
                  color: scheme.secondary.withValues(alpha: 0.55),
                  borderRadius: AppRadius.controls,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    child,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lessons as coloured strips, each with its own mark, under the note
/// that they are reflections, not part of the record.
class SiraLessonStrips extends StatelessWidget {
  const SiraLessonStrips({super.key, required this.lessons});

  static const List<IconData> _marks = <IconData>[
    Icons.favorite_border_rounded,
    Icons.menu_book_outlined,
    Icons.forum_outlined,
    Icons.lightbulb_outline_rounded,
    Icons.shield_outlined,
    Icons.volunteer_activism_outlined,
  ];

  final List<String> lessons;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SakinaDecor decor = SakinaDecor.of(context);
    final List<SiraTone> tones = SiraTone.cycle(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.ms),
          child: Text(
            l10nOf(context).siraLessonsNote,
            style: theme.textTheme.bodySmall?.copyWith(
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
        for (int i = 0; i < lessons.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: ClipRRect(
              borderRadius: AppRadius.controls,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Container(
                        width: 48,
                        color: tones[i % tones.length].color,
                        child: Icon(
                          _marks[i % _marks.length],
                          color: tones[i % tones.length].onColor,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.ms,
                          vertical: AppSpacing.sm,
                        ),
                        color: Color.alphaBlend(
                          tones[i % tones.length].color.withValues(alpha: 0.12),
                          decor.card,
                        ),
                        child: Text(
                          lessons[i],
                          style: theme.textTheme.bodyLarge?.copyWith(
                            height: 1.7,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Numbered rows with a coloured number, for achievements.
class SiraNumberedList extends StatelessWidget {
  const SiraNumberedList({super.key, required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final List<SiraTone> tones = SiraTone.cycle(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: scheme.secondary.withValues(alpha: 0.6),
                borderRadius: AppRadius.controls,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  ExcludeSemantics(
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tones[i % tones.length].color,
                      ),
                      child: Text(
                        context.digits(i + 1),
                        textScaler: TextScaler.noScaling,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: tones[i % tones.length].onColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.ms),
                  Expanded(
                    child: Text(
                      items[i],
                      style: theme.textTheme.bodyLarge?.copyWith(height: 1.7),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A highlighted fact under a lamp.
class SiraDidYouKnow extends StatelessWidget {
  const SiraDidYouKnow({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SakinaDecor decor = SakinaDecor.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.page,
        AppSpacing.md,
        AppSpacing.page,
        0,
      ),
      child: MergeSemantics(
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              decor.accent.withValues(alpha: 0.16),
              decor.card,
            ),
            borderRadius: AppRadius.card,
            border: Border.all(color: decor.accent, width: 1.5),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ExcludeSemantics(
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: decor.accent,
                  ),
                  child: Icon(
                    Icons.lightbulb_outline_rounded,
                    color: decor.onAccent,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.ms),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10nOf(context).siraDidYouKnow,
                      style: AppTypography.script.copyWith(
                        fontSize: 22,
                        height: 1.4,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    Text(
                      text,
                      style: theme.textTheme.bodyLarge?.copyWith(height: 1.7),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One station on a horizontal life timeline.
class SiraStation {
  const SiraStation({
    required this.icon,
    required this.title,
    required this.target,
  });

  final IconData icon;
  final String title;

  /// The section this station moves to.
  final GlobalKey target;
}

/// The stations of a life in a row, joined by arrows; each moves the page
/// to its section.
class SiraLifeTimeline extends StatelessWidget {
  const SiraLifeTimeline({
    super.key,
    required this.title,
    required this.stations,
  });

  final String title;
  final List<SiraStation> stations;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SakinaDecor decor = SakinaDecor.of(context);
    final List<SiraTone> tones = SiraTone.cycle(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            child: Row(
              children: <Widget>[
                ExcludeSemantics(
                  child: Icon(Icons.timeline_rounded, color: decor.accent),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (int i = 0; i < stations.length; i++) ...<Widget>[
                    if (i > 0)
                      ExcludeSemantics(
                        child: Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.md),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: Icon(
                              Directionality.of(context) == TextDirection.rtl
                                  ? Icons.west_rounded
                                  : Icons.east_rounded,
                              size: 18,
                              color: decor.accent,
                            ),
                          ),
                        ),
                      ),
                    _StationCard(
                      number: i + 1,
                      station: stations[i],
                      tone: tones[i % tones.length],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StationCard extends StatelessWidget {
  const _StationCard({
    required this.number,
    required this.station,
    required this.tone,
  });

  final int number;
  final SiraStation station;
  final SiraTone tone;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SakinaDecor decor = SakinaDecor.of(context);
    return SizedBox(
      width: 124,
      child: Semantics(
        button: true,
        hint: l10nOf(context).siraJumpHint,
        child: Material(
          color: decor.card,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.controls,
            side: BorderSide(color: tone.color.withValues(alpha: 0.6)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              final BuildContext? target = station.target.currentContext;
              if (target == null) return;
              Scrollable.ensureVisible(
                target,
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                children: <Widget>[
                  ExcludeSemantics(
                    child: Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tone.color,
                      ),
                      child: Text(
                        context.digits(number),
                        textScaler: TextScaler.noScaling,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: tone.onColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ExcludeSemantics(
                    child: Icon(station.icon, color: tone.color, size: 26),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    station.title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A card with a parchment edge for quoted text: a decorative frame
/// around [child].
class SiraScrollFrame extends StatelessWidget {
  const SiraScrollFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final SakinaDecor decor = SakinaDecor.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        borderRadius: AppRadius.card,
        border: Border.all(color: decor.accent, width: 1.5),
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.ms),
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            scheme.secondary.withValues(alpha: 0.6),
            decor.card,
          ),
          borderRadius: AppRadius.controls,
          border: Border.all(color: decor.accent.withValues(alpha: 0.45)),
        ),
        child: child,
      ),
    );
  }
}
