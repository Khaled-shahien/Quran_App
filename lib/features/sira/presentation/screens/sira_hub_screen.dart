import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:sakina_app/l10n/localization.dart';

import '../../../../core/accessibility/digit_style.dart';
import '../../../../core/theme/app_design.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/animated_entrance.dart';
import '../../../../core/widgets/geometric_pattern.dart';
import '../../../../core/widgets/sakina_card.dart';
import '../../../../core/widgets/sakina_hero_app_bar.dart';
import '../../domain/entities/sira_entities.dart';
import '../../domain/entities/sira_item.dart';
import '../../domain/services/sira_text.dart';
import '../providers/sira_favorites_controller.dart';
import '../providers/sira_progress_controller.dart';
import '../widgets/sira_widgets.dart';

/// "السيرة والصحابة": the way into the battles, the companions and the
/// saved items. Opened from its home tile only.
class SiraHubScreen extends StatelessWidget {
  const SiraHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    return SiraCatalogGate(
      title: l10n.siraTitle,
      builder: (context, catalog) {
        final SiraProgressController progress = context
            .watch<SiraProgressController>();
        final int saved = context.watch<SiraFavoritesController>().items.length;
        final List<_HubEntry> entries = <_HubEntry>[
          _HubEntry(
            title: l10n.siraBattlesTitle,
            subtitle: l10n.siraBattlesSubtitle(
              context.digits(catalog.battles.length),
            ),
            progress: l10n.siraProgressLabel(
              context.digits(progress.readCount(SiraKind.battle)),
              context.digits(catalog.battles.length),
            ),
            icon: Icons.flag_outlined,
            route: '/sira/battles',
          ),
          _HubEntry(
            title: l10n.siraCompanionsTitle,
            subtitle: l10n.siraCompanionsSubtitle(
              context.digits(catalog.companions.length),
            ),
            progress: l10n.siraProgressLabel(
              context.digits(progress.readCount(SiraKind.companion)),
              context.digits(catalog.companions.length),
            ),
            icon: Icons.groups_2_outlined,
            route: '/sira/companions',
          ),
          _HubEntry(
            title: l10n.siraSavedTitle,
            subtitle: l10n.siraSavedSubtitle(context.digits(saved)),
            icon: Icons.bookmarks_outlined,
            route: '/sira/saved',
          ),
        ];
        return SakinaHeroScaffold(
          title: l10n.siraTitle,
          slivers: <Widget>[
            SliverToBoxAdapter(child: _HubIntro(catalog: catalog)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.md,
                AppSpacing.page,
                0,
              ),
              sliver: SliverList.separated(
                itemCount: entries.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.ms),
                itemBuilder: (context, index) => AnimatedEntrance(
                  delay: Duration(milliseconds: 60 * index),
                  child: _HubCard(entry: entries[index]),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SiraContentNotice()),
          ],
        );
      },
    );
  }
}

class _HubEntry {
  const _HubEntry({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
    this.progress,
  });

  final String title;
  final String subtitle;
  final String? progress;
  final IconData icon;
  final String route;
}

class _HubIntro extends StatelessWidget {
  const _HubIntro({required this.catalog});

  final SiraCatalog catalog;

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
      child: SakinaCard(
        tone: SakinaCardTone.feature,
        padding: EdgeInsets.zero,
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: GeometricPattern(
                pattern: decor.pattern,
                color: decor.onFeature.withValues(alpha: 0.07),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                l10nOf(context).siraHubIntro,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: decor.onFeature,
                  height: 1.8,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HubCard extends StatelessWidget {
  const _HubCard({required this.entry});

  final _HubEntry entry;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final SakinaDecor decor = SakinaDecor.of(context);
    return SakinaCard(
      onTap: () => context.push(entry.route),
      semanticLabel: <String>[
        entry.title,
        entry.subtitle,
        ?entry.progress,
      ].join(arabicComma),
      child: Row(
        children: <Widget>[
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.secondary,
              border: Border.all(color: decor.accent),
            ),
            child: Icon(entry.icon, color: scheme.primary),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  entry.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(entry.subtitle, style: theme.textTheme.bodyMedium),
                if (entry.progress case final String progress) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    progress,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}
