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
import '../../../../core/widgets/section_header.dart';
import '../../domain/entities/sira_entities.dart';
import '../../domain/entities/sira_item.dart';
import '../../domain/services/sira_filters.dart';
import '../../domain/services/sira_text.dart';
import '../providers/sira_controller.dart';
import '../providers/sira_favorites_controller.dart';
import '../providers/sira_progress_controller.dart';
import '../widgets/sira_widgets.dart';

/// صحابة رسول الله ﷺ: featured companions, categories, an alphabetical
/// index and search over names, titles and stories.
class CompanionsScreen extends StatelessWidget {
  const CompanionsScreen({super.key});

  @override
  Widget build(BuildContext context) => SiraCatalogGate(
    title: l10nOf(context).siraCompanionsTitle,
    builder: (context, catalog) => _CompanionsView(catalog: catalog),
  );
}

class _CompanionsView extends StatefulWidget {
  const _CompanionsView({required this.catalog});

  final SiraCatalog catalog;

  @override
  State<_CompanionsView> createState() => _CompanionsViewState();
}

class _CompanionsViewState extends State<_CompanionsView> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  CompanionCategory? _category;
  String? _letter;
  bool _alphabetical = false;

  bool get _filtered =>
      _query.trim().isNotEmpty || _category != null || _letter != null;

  void _clear() {
    _search.clear();
    setState(() {
      _query = '';
      _category = null;
      _letter = null;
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
    final List<Companion> companions = filterCompanions(
      catalog,
      index: context.read<SiraController>().searchIndex,
      query: _query,
      category: _category,
      letter: _letter,
      alphabeticalOrder: _alphabetical || _letter != null,
    );
    final List<Companion> featured = <Companion>[
      for (final Companion c in catalog.companions)
        if (c.featured) c,
    ];
    final CategoryInfo? info = _category == null
        ? null
        : catalog.categoryInfo(_category!);
    return SakinaHeroScaffold(
      title: l10n.siraCompanionsTitle,
      slivers: <Widget>[
        SliverToBoxAdapter(child: _CompanionsIntro(catalog: catalog)),
        if (!_filtered && featured.isNotEmpty) ...<Widget>[
          SliverToBoxAdapter(child: SectionHeader(title: l10n.siraFeatured)),
          SliverToBoxAdapter(child: _FeaturedStrip(companions: featured)),
        ],
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.page,
              AppSpacing.md,
              AppSpacing.page,
              0,
            ),
            child: TextField(
              key: const Key('sira-companions-search'),
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: l10n.siraSearchCompanionsHint,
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
            label: l10n.siraCategories,
            children: <Widget>[
              _choice(l10n.siraAll, _category == null, () => _category = null),
              for (final CategoryInfo c in catalog.categories)
                _choice(
                  c.title,
                  _category == c.category,
                  () => _category = c.category,
                ),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: SiraChipRow(
            label: l10n.siraBrowseByLetter,
            children: <Widget>[
              _choice(l10n.siraAll, _letter == null, () => _letter = null),
              for (final String letter in companionLetters(catalog.companions))
                _choice(letter, _letter == letter, () => _letter = letter),
            ],
          ),
        ),
        if (info != null)
          SliverToBoxAdapter(
            child: _CategoryNote(info: info, catalog: catalog),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.page,
              AppSpacing.sm,
              AppSpacing.page,
              AppSpacing.xs,
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              children: <Widget>[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.siraResultCount(context.digits(companions.length)),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                if (_filtered)
                  TextButton(
                    onPressed: _clear,
                    child: Text(l10n.siraClearFilters),
                  )
                else
                  FilterChip(
                    label: Text(l10n.siraAlphabetical),
                    avatar: const Icon(Icons.sort_by_alpha_rounded, size: 18),
                    selected: _alphabetical,
                    onSelected: (value) =>
                        setState(() => _alphabetical = value),
                  ),
              ],
            ),
          ),
        ),
        if (companions.isEmpty)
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
            sliver: SliverList.separated(
              itemCount: companions.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.ms),
              itemBuilder: (context, index) =>
                  CompanionCard(companion: companions[index]),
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

class _CompanionsIntro extends StatelessWidget {
  const _CompanionsIntro({required this.catalog});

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
                l10nOf(context).siraAboutCompanions,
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
                for (final SiraParagraph p in catalog.companionsIntro)
                  SiraParagraphView(paragraph: p, catalog: catalog),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Why the chosen category holds the companions it does.
class _CategoryNote extends StatelessWidget {
  const _CategoryNote({required this.info, required this.catalog});

  final CategoryInfo info;
  final SiraCatalog catalog;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(
      AppSpacing.page,
      AppSpacing.ms,
      AppSpacing.page,
      0,
    ),
    child: SakinaCard(
      child: SiraParagraphView(
        paragraph: SiraParagraph(text: info.note, refs: info.refs),
        catalog: catalog,
      ),
    ),
  );
}

/// The featured companions, side by side.
class _FeaturedStrip extends StatelessWidget {
  const _FeaturedStrip({required this.companions});

  final List<Companion> companions;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double scale = MediaQuery.textScalerOf(context).scale(1);
    final double width = 128 + 24 * (scale - 1).clamp(0, 2);
    // The cards take the height of the tallest, so large text never
    // overflows a fixed strip.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final (int i, Companion c) in companions.indexed)
              Padding(
                padding: EdgeInsetsDirectional.only(
                  end: i == companions.length - 1 ? 0 : AppSpacing.ms,
                ),
                child: SizedBox(
                  width: width,
                  child: SakinaCard(
                    key: Key('sira-featured-${c.id}'),
                    tone: SakinaCardTone.feature,
                    padding: const EdgeInsets.all(AppSpacing.ms),
                    onTap: () =>
                        context.push(SiraItemKey.companion(c.id).location),
                    semanticLabel: <String>[
                      c.name,
                      if (c.titles.isNotEmpty) c.titles.first,
                    ].join(arabicComma),
                    child: Column(
                      children: <Widget>[
                        CompanionMedallion(companion: c, size: 52),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          c.name,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: SakinaDecor.of(context).onFeature,
                          ),
                        ),
                        if (c.titles.isNotEmpty)
                          Text(
                            c.titles.first,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: SakinaDecor.of(context).onFeatureMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A companion's card in lists: emblem, name, best-known title, summary.
class CompanionCard extends StatelessWidget {
  const CompanionCard({super.key, required this.companion, this.role});

  final Companion companion;

  /// The companion's part in a battle, when listed on the battle's page.
  final String? role;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final l10n = l10nOf(context);
    final SiraItemKey item = SiraItemKey.companion(companion.id);
    final bool read = context.watch<SiraProgressController>().isRead(item);
    final bool saved = context.watch<SiraFavoritesController>().contains(item);
    return SakinaCard(
      key: Key('sira-companion-${companion.id}'),
      onTap: () => context.push(item.location),
      semanticLabel: <String>[
        companion.name,
        if (companion.titles.isNotEmpty) companion.titles.first,
        ?role,
        if (read) l10n.siraReadLabel,
        if (saved) l10n.siraSavedLabel,
      ].join(arabicComma),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CompanionMedallion(companion: companion, size: 52),
          const SizedBox(width: AppSpacing.ms),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  companion.name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  companion.honorific,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (companion.titles.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    companion.titles.join(arabicComma),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Text(
                  role ?? companion.summary,
                  maxLines: role == null ? 3 : null,
                  overflow: role == null ? TextOverflow.ellipsis : null,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
                ),
                if (read || saved) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: <Widget>[
                      if (read) const SiraReadMark(),
                      if (saved)
                        Icon(
                          Icons.bookmark_rounded,
                          size: 18,
                          color: scheme.primary,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
