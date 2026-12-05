import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:sakina_app/l10n/localization.dart';

import '../../../../core/accessibility/digit_style.dart';
import '../../../../core/feedback/feedback_service.dart';
import '../../../../core/theme/app_design.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/sakina_card.dart';
import '../../../../core/widgets/sakina_hero_app_bar.dart';
import '../../domain/entities/sira_entities.dart';
import '../../domain/entities/sira_item.dart';
import '../../domain/services/sira_filters.dart';
import '../../domain/services/sira_text.dart';
import '../providers/sira_controller.dart';
import '../providers/sira_favorites_controller.dart';
import '../providers/sira_progress_controller.dart';
import '../widgets/sira_widgets.dart';

/// غزوات الرسول ﷺ: every battle in chronological order, with search and
/// filters by Hijri year and by kind (غزوة or سرية).
class BattlesScreen extends StatelessWidget {
  const BattlesScreen({super.key});

  @override
  Widget build(BuildContext context) => SiraCatalogGate(
    title: l10nOf(context).siraBattlesTitle,
    builder: (context, catalog) => _BattlesView(catalog: catalog),
  );
}

class _BattlesView extends StatefulWidget {
  const _BattlesView({required this.catalog});

  final SiraCatalog catalog;

  @override
  State<_BattlesView> createState() => _BattlesViewState();
}

class _BattlesViewState extends State<_BattlesView> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  int? _year;
  BattleKind? _kind;

  bool get _filtered =>
      _query.trim().isNotEmpty || _year != null || _kind != null;

  void _clear() {
    _search.clear();
    setState(() {
      _query = '';
      _year = null;
      _kind = null;
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final SiraCatalog catalog = widget.catalog;
    final List<Battle> battles = filterBattles(
      catalog,
      index: context.read<SiraController>().searchIndex,
      query: _query,
      year: _year,
      kind: _kind,
    );
    return SakinaHeroScaffold(
      title: l10n.siraBattlesTitle,
      slivers: <Widget>[
        SliverToBoxAdapter(child: _KindsIntro(catalog: catalog)),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.page,
              AppSpacing.md,
              AppSpacing.page,
              0,
            ),
            child: TextField(
              key: const Key('sira-battles-search'),
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: l10n.siraSearchBattlesHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l10n.siraClearSearch,
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SiraChipRow(
            label: l10n.siraFilterKind,
            children: <Widget>[
              _choice(l10n.siraAll, _kind == null, () => _kind = null),
              _choice(
                l10n.siraKindGhazawat,
                _kind == BattleKind.ghazwa,
                () => _kind = BattleKind.ghazwa,
              ),
              _choice(
                l10n.siraKindSaraya,
                _kind == BattleKind.sariyya,
                () => _kind = BattleKind.sariyya,
              ),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: SiraChipRow(
            label: l10n.siraFilterYear,
            children: <Widget>[
              _choice(l10n.siraAllYears, _year == null, () => _year = null),
              for (final int year in catalog.battleYears)
                _choice(
                  l10n.siraYearChip(context.digits(year)),
                  _year == year,
                  () => _year = year,
                ),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.page,
              AppSpacing.sm,
              AppSpacing.page,
              AppSpacing.xs,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      l10n.siraResultCount(context.digits(battles.length)),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                ),
                if (_filtered)
                  TextButton(
                    onPressed: _clear,
                    child: Text(l10n.siraClearFilters),
                  ),
              ],
            ),
          ),
        ),
        if (battles.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.search_off_rounded,
              message: l10n.siraNoResults,
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.page,
              AppSpacing.xs,
              AppSpacing.page,
              0,
            ),
            sliver: SliverList.builder(
              itemCount: battles.length,
              itemBuilder: (context, index) => _TimelineEntry(
                battle: battles[index],
                showYear:
                    index == 0 ||
                    battles[index - 1].hijri.year != battles[index].hijri.year,
                last: index == battles.length - 1,
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SiraContentNotice()),
      ],
    );
  }

  Widget _choice(String label, bool selected, VoidCallback select) =>
      ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          playFeedback(context, FeedbackEvent.selection);
          setState(select);
        },
      );
}

/// What a غزوة and a سرية are, and the count the historians give.
class _KindsIntro extends StatelessWidget {
  const _KindsIntro({required this.catalog});

  final SiraCatalog catalog;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.page,
        AppSpacing.md,
        AppSpacing.page,
        0,
      ),
      child: SakinaCard(
        tone: SakinaCardTone.tinted,
        padding: EdgeInsets.zero,
        child: Theme(
          data: theme.copyWith(dividerColor: Colors.transparent),
          // Its own surface, so the tile's ink shows above the card's fill.
          child: Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              leading: Icon(
                Icons.lightbulb_outline_rounded,
                color: SakinaDecor.of(context).accent,
              ),
              title: Text(
                l10nOf(context).siraAboutKinds,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              children: <Widget>[
                for (final SiraParagraph p in catalog.battlesIntro)
                  SiraParagraphView(paragraph: p, catalog: catalog),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One battle on the timeline: a year marker when the year changes, a
/// rail, and the battle's card.
class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({
    required this.battle,
    required this.showYear,
    required this.last,
  });

  final Battle battle;
  final bool showYear;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final SakinaDecor decor = SakinaDecor.of(context);
    final l10n = l10nOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showYear)
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.ms,
              bottom: AppSpacing.sm,
            ),
            child: Semantics(
              header: true,
              child: Text(
                l10n.siraYearHeading(context.digits(battle.hijri.year)),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ExcludeSemantics(
                child: SizedBox(
                  width: AppSpacing.lg,
                  child: Column(
                    children: <Widget>[
                      const SizedBox(height: AppSpacing.lg),
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: battle.kind == BattleKind.ghazwa
                              ? scheme.primary
                              : decor.card,
                          border: Border.all(color: scheme.primary, width: 2),
                        ),
                      ),
                      if (!last)
                        Expanded(
                          child: Container(
                            width: 2,
                            color: scheme.outlineVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.ms),
                  child: BattleCard(battle: battle),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A battle's card in lists: emblem, kind, date, place and summary.
class BattleCard extends StatelessWidget {
  const BattleCard({super.key, required this.battle, this.role});

  final Battle battle;

  /// The companion's part in the battle, when listed on their profile.
  final String? role;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final l10n = l10nOf(context);
    final SiraItemKey item = SiraItemKey.battle(battle.id);
    final bool read = context.watch<SiraProgressController>().isRead(item);
    final bool saved = context.watch<SiraFavoritesController>().contains(item);
    final String kind = battle.kind == BattleKind.ghazwa
        ? l10n.siraKindGhazwa
        : l10n.siraKindSariyya;
    final String place = battle.locationName;
    return SakinaCard(
      key: Key('sira-battle-${battle.id}'),
      onTap: () => context.push(item.location),
      semanticLabel: <String>[
        battle.name,
        kind,
        context.digits(battle.hijri.label),
        place,
        ?role,
        if (read) l10n.siraReadLabel,
        if (saved) l10n.siraSavedLabel,
      ].join(arabicComma),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          BattleMedallion(motif: battle.motif, size: 52),
          const SizedBox(width: AppSpacing.ms),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    BattleKindBadge(kind: battle.kind),
                    if (read) const SiraReadMark(),
                    if (saved)
                      Icon(
                        Icons.bookmark_rounded,
                        size: 18,
                        color: scheme.primary,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  battle.name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${context.digits(battle.hijri.label)}$arabicComma$place',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  role ?? battle.summary,
                  maxLines: role == null ? 3 : null,
                  overflow: role == null ? TextOverflow.ellipsis : null,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
