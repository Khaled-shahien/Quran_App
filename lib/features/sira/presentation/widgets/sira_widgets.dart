import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sakina_app/l10n/localization.dart';

import '../../../../core/accessibility/digit_style.dart';
import '../../../../core/feedback/feedback_service.dart';
import '../../../../core/theme/app_design.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/arabic_text.dart';
import '../../../../core/widgets/geometric_pattern.dart';
import '../../../../core/widgets/pulse_loader.dart';
import '../../../../core/widgets/sakina_card.dart';
import '../../../../core/widgets/sakina_hero_app_bar.dart';
import '../../../../core/widgets/status_view.dart';
import '../../../hadeath/data/hadith_library.dart';
import '../../../hadeath/presentation/screens/hadeath_details_screen.dart';
import '../../domain/entities/sira_entities.dart';
import '../../domain/entities/sira_item.dart';
import '../../domain/services/sira_filters.dart';
import '../../domain/services/sira_text.dart';
import '../providers/sira_controller.dart';
import '../providers/sira_favorites_controller.dart';
import '../providers/sira_progress_controller.dart';

/// Shows a loader or an error until the catalog is ready, then [builder].
/// Starts loading on first build.
class SiraCatalogGate extends StatefulWidget {
  const SiraCatalogGate({
    super.key,
    required this.title,
    required this.builder,
  });

  final String title;
  final Widget Function(BuildContext context, SiraCatalog catalog) builder;

  @override
  State<SiraCatalogGate> createState() => _SiraCatalogGateState();
}

class _SiraCatalogGateState extends State<SiraCatalogGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SiraController>().ensureLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final SiraController controller = context.watch<SiraController>();
    final SiraCatalog? catalog = controller.catalog;
    if (catalog != null) return widget.builder(context, catalog);
    final l10n = l10nOf(context);
    return SakinaHeroScaffold(
      title: widget.title,
      slivers: <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: controller.hasError
              ? StatusView.error(
                  message: l10n.siraLoadError,
                  actionLabel: l10n.retry,
                  onAction: controller.ensureLoaded,
                )
              : const Center(child: PulseLoader(lines: 6)),
        ),
      ],
    );
  }
}

/// A detail page with a reading-progress bar under its header. The item
/// is recorded as read once the reader nears the end of the page.
class SiraReadingScaffold extends StatefulWidget {
  const SiraReadingScaffold({
    super.key,
    required this.title,
    required this.item,
    required this.slivers,
    this.actions,
  });

  final String title;
  final SiraItemKey item;
  final List<Widget> slivers;
  final List<Widget>? actions;

  @override
  State<SiraReadingScaffold> createState() => _SiraReadingScaffoldState();
}

class _SiraReadingScaffoldState extends State<SiraReadingScaffold> {
  final ScrollController _controller = ScrollController();
  final ValueNotifier<double> _progress = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _controller.addListener(_update);
    // A page shorter than the screen is read as soon as it is shown.
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  void _update() {
    if (!mounted || !_controller.hasClients) return;
    final ScrollPosition position = _controller.position;
    final double max = position.maxScrollExtent;
    final double value = max <= 0 ? 1 : (position.pixels / max).clamp(0.0, 1.0);
    _progress.value = value;
    if (value >= 0.9) {
      final SiraProgressController? progress = context
          .read<SiraProgressController?>();
      if (progress != null && !progress.isRead(widget.item)) {
        progress.markRead(widget.item);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final SakinaDecor decor = SakinaDecor.of(context);
    final l10n = l10nOf(context);
    return Scaffold(
      body: CustomScrollView(
        controller: _controller,
        slivers: <Widget>[
          SakinaHeroAppBar(
            title: widget.title,
            actions: widget.actions,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(4),
              child: ValueListenableBuilder<double>(
                valueListenable: _progress,
                builder: (context, value, _) => Semantics(
                  label: l10n.siraReadingProgress,
                  value: context.digits('${(value * 100).round()}%'),
                  child: LinearProgressIndicator(
                    value: value,
                    minHeight: 4,
                    color: decor.accent,
                    backgroundColor: decor.onFeature.withValues(alpha: 0.15),
                  ),
                ),
              ),
            ),
          ),
          MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: SliverMainAxisGroup(slivers: widget.slivers),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
            ),
          ),
        ],
      ),
    );
  }
}

/// Saves or unsaves an item; announced with its state.
class SiraFavoriteButton extends StatelessWidget {
  const SiraFavoriteButton({super.key, required this.item, this.color});

  final SiraItemKey item;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final SiraFavoritesController favorites = context
        .watch<SiraFavoritesController>();
    final bool saved = favorites.contains(item);
    final l10n = l10nOf(context);
    return IconButton(
      tooltip: saved ? l10n.siraUnsave : l10n.siraSave,
      isSelected: saved,
      color: color,
      icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border),
      onPressed: () async {
        playFeedback(context, FeedbackEvent.favorite);
        final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
        final bool nowSaved = await favorites.toggle(item);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                nowSaved ? l10n.siraSavedMessage : l10n.siraUnsavedMessage,
              ),
              duration: const Duration(seconds: 2),
            ),
          );
      },
    );
  }
}

/// Hands [text] to the system share sheet.
class SiraShareButton extends StatelessWidget {
  const SiraShareButton({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: l10nOf(context).siraShare,
    icon: const Icon(Icons.share_outlined),
    onPressed: () => SharePlus.instance.share(ShareParams(text: text)),
  );
}

/// The drawing on a battle's medallion: a place or an object, never a
/// person.
IconData battleMotifIcon(BattleMotif motif) => switch (motif) {
  BattleMotif.wells => Icons.water_drop_outlined,
  BattleMotif.mountain => Icons.landscape_outlined,
  BattleMotif.trench => Icons.dehaze_rounded,
  BattleMotif.fortress => Icons.fort_outlined,
  BattleMotif.water => Icons.waves_rounded,
  BattleMotif.banner => Icons.flag_outlined,
  BattleMotif.kaaba => Icons.mosque_outlined,
  BattleMotif.valley => Icons.terrain_outlined,
  BattleMotif.walls => Icons.fence_outlined,
  BattleMotif.route => Icons.route_outlined,
};

/// A round emblem with the battle's motif over the app's geometric
/// pattern. Decorative.
class BattleMedallion extends StatelessWidget {
  const BattleMedallion({super.key, required this.motif, this.size = 56});

  final BattleMotif motif;
  final double size;

  @override
  Widget build(BuildContext context) {
    final SakinaDecor decor = SakinaDecor.of(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: decor.heroColors,
            ),
            border: Border.all(color: decor.accent, width: 1.5),
          ),
          child: ClipOval(
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: GeometricPattern(
                    pattern: decor.pattern,
                    color: decor.onFeature.withValues(alpha: 0.14),
                  ),
                ),
                Center(
                  child: Icon(
                    battleMotifIcon(motif),
                    size: size * 0.46,
                    color: decor.onFeature,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A round emblem with the first letter of a companion's name, in
/// calligraphic type. No likeness of any person is drawn. Decorative.
class CompanionMedallion extends StatelessWidget {
  const CompanionMedallion({
    super.key,
    required this.companion,
    this.size = 56,
  });

  final Companion companion;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final SakinaDecor decor = SakinaDecor.of(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.secondary,
            border: Border.all(color: decor.accent, width: 1.5),
          ),
          child: ClipOval(
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: GeometricPattern(
                    pattern: decor.pattern,
                    color: scheme.primary.withValues(alpha: 0.12),
                  ),
                ),
                Center(
                  child: Text(
                    companionInitial(companion),
                    // A drawn emblem sized to its circle, hidden from
                    // screen readers; the name is always shown beside it.
                    textScaler: TextScaler.noScaling,
                    style: AppTypography.script.copyWith(
                      fontSize: size * 0.42,
                      height: 1.2,
                      color: scheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small label for a غزوة or a سرية.
class BattleKindBadge extends StatelessWidget {
  const BattleKindBadge({super.key, required this.kind});

  final BattleKind kind;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final SakinaDecor decor = SakinaDecor.of(context);
    final l10n = l10nOf(context);
    final bool ghazwa = kind == BattleKind.ghazwa;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: ghazwa ? scheme.primary.withValues(alpha: 0.10) : null,
        borderRadius: AppRadius.pill,
        border: Border.all(color: ghazwa ? scheme.primary : decor.accent),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            ghazwa ? Icons.star_rounded : Icons.outlined_flag_rounded,
            size: 14,
            color: ghazwa ? scheme.primary : decor.accent,
          ),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            ghazwa ? l10n.siraKindGhazwa : l10n.siraKindSariyya,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

/// Marks a statement that is not firmly established. Shape and wording
/// carry the meaning, not colour alone.
class EvidenceBadge extends StatelessWidget {
  const EvidenceBadge({super.key, required this.status});

  final EvidenceStatus status;

  @override
  Widget build(BuildContext context) {
    if (status == EvidenceStatus.established) return const SizedBox.shrink();
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final SakinaDecor decor = SakinaDecor.of(context);
    final l10n = l10nOf(context);
    final bool disputed = status == EvidenceStatus.disputed;
    final Color tone = disputed ? decor.warning : scheme.onSurfaceVariant;
    return Tooltip(
      message: l10n.siraEvidenceHelp,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          borderRadius: AppRadius.chip,
          border: Border.all(color: tone),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              disputed ? Icons.balance_rounded : Icons.menu_book_outlined,
              size: 14,
              color: tone,
            ),
            const SizedBox(width: AppSpacing.xxs),
            Flexible(
              child: Text(
                disputed
                    ? l10n.siraEvidenceDisputed
                    : l10n.siraEvidenceReported,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A paragraph with its evidence badge and a short line of sources.
class SiraParagraphView extends StatelessWidget {
  const SiraParagraphView({
    super.key,
    required this.paragraph,
    required this.catalog,
  });

  final SiraParagraph paragraph;
  final SiraCatalog catalog;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final l10n = l10nOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.ms),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (paragraph.status != EvidenceStatus.established) ...<Widget>[
            EvidenceBadge(status: paragraph.status),
            const SizedBox(height: AppSpacing.xs),
          ],
          Text(
            paragraph.text,
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.8),
          ),
          if (paragraph.refs.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.siraCited(citationsLine(catalog, paragraph.refs)),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A titled card that holds one part of a detail page.
class SiraBlock extends StatelessWidget {
  const SiraBlock({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.tone = SakinaCardTone.plain,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final SakinaCardTone tone;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SakinaDecor decor = SakinaDecor.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.page,
        AppSpacing.ms,
        AppSpacing.page,
        0,
      ),
      child: SakinaCard(
        tone: tone,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                ExcludeSemantics(
                  child: Icon(icon, size: 20, color: decor.accent),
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
            const SizedBox(height: AppSpacing.ms),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// A list item with a small leading mark.
class SiraBullet extends StatelessWidget {
  const SiraBullet({super.key, required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: ExcludeSemantics(
              child: Icon(
                icon ?? Icons.circle,
                size: icon == null ? 8 : 18,
                color: SakinaDecor.of(context).accent,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyLarge?.copyWith(height: 1.7),
            ),
          ),
        ],
      ),
    );
  }
}

/// A label and its value, stacked so long values wrap at large text.
class SiraFact extends StatelessWidget {
  const SiraFact({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.ms),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              context.digits(value),
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Verses copied from the Quran asset, shown as the guide shows them.
class QuranExcerptView extends StatelessWidget {
  const QuranExcerptView({super.key, required this.excerpt});

  final QuranExcerpt excerpt;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String surah = displaySurahName(excerpt.surahName);
    final String range = excerpt.from == excerpt.to
        ? '${excerpt.from}'
        : '${excerpt.from}-${excerpt.to}';
    final String text = <String>[
      for (int i = 0; i < excerpt.verses.length; i++)
        '${excerpt.verses[i]} ﴿'
            '${applyDigitStyle('${excerpt.from + i}', DigitStyle.arabic)}'
            '﴾',
    ].join(' ');
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.ms),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: scheme.secondary,
              borderRadius: AppRadius.controls,
            ),
            child: SelectionArea(
              child: Text(
                text,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.justify,
                style: AppTypography.script.copyWith(
                  fontSize: 20,
                  height: 2,
                  fontWeight: FontWeight.w400,
                  color: scheme.onSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '[$surah: ${context.digits(range)}]',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.primary,
            ),
          ),
          if (excerpt.note case final String note) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(note, style: theme.textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }
}

/// A hadith copied from the bundled library, with its grade and takhrij.
/// Opens the library's page for the hadith, which carries its explanation.
class HadithExcerptView extends StatelessWidget {
  const HadithExcerptView({super.key, required this.excerpt});

  final HadithExcerpt excerpt;

  Future<void> _open(BuildContext context) async {
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final String failed = l10nOf(context).siraHadithOpenError;
    try {
      final HadithLibrary library = await HadithLibrary.load();
      final HadithLibraryItem item = library.items.firstWhere(
        (i) => i.id == excerpt.libraryId,
      );
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => HadeathDetailsScreen(hadeath: item.toEntity()),
        ),
      );
    } on Object catch (error) {
      debugPrint('Sira hadith ${excerpt.libraryId} failed to open: $error');
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final SakinaDecor decor = SakinaDecor.of(context);
    final l10n = l10nOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.ms),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadius.controls,
          border: BorderDirectional(
            start: BorderSide(color: decor.accent, width: 3),
          ),
          color: scheme.primary.withValues(alpha: 0.05),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                excerpt.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SelectionArea(
                child: Text(
                  excerpt.text,
                  textDirection: TextDirection.rtl,
                  style: theme.textTheme.bodyLarge?.copyWith(height: 1.9),
                ),
              ),
              if (excerpt.note case final String note) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  note,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.siraHadithGrade(excerpt.grade),
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: decor.success,
                ),
              ),
              if (excerpt.reference.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  l10n.siraCited(context.digits(excerpt.reference)),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: () => _open(context),
                  icon: const Icon(Icons.menu_book_rounded),
                  label: Text(l10n.siraHadithOpen),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The books a page draws on.
class SiraSourcesList extends StatelessWidget {
  const SiraSourcesList({
    super.key,
    required this.cites,
    required this.catalog,
  });

  final List<RefCite> cites;
  final SiraCatalog catalog;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final RefCite cite in cites)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: ExcludeSemantics(
                      child: Icon(
                        Icons.auto_stories_outlined,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          citationText(catalog, cite),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (catalog.references[cite.refId]?.author
                            case final String author)
                          Text(
                            author,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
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

/// The notice that ends every page: the content's standing and how its
/// marks read.
class SiraContentNotice extends StatelessWidget {
  const SiraContentNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final l10n = l10nOf(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.page,
        AppSpacing.md,
        AppSpacing.page,
        0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ExcludeSemantics(
            child: Icon(
              Icons.info_outline,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              '${l10n.siraContentNotice} ${l10n.siraEvidenceHelp}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small check shown on items already read.
class SiraReadMark extends StatelessWidget {
  const SiraReadMark({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SakinaDecor decor = SakinaDecor.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(Icons.check_circle_rounded, size: 16, color: decor.success),
        const SizedBox(width: AppSpacing.xxs),
        Text(
          l10nOf(context).siraReadLabel,
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// A labelled row of filter chips that scrolls sideways.
class SiraChipRow extends StatelessWidget {
  const SiraChipRow({super.key, required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.page,
        AppSpacing.sm,
        AppSpacing.page,
        0,
      ),
      child: Row(
        children: <Widget>[
          for (final Widget chip in children)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
              child: chip,
            ),
        ],
      ),
    ),
  );
}
