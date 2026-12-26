import 'package:sakina_app/core/widgets/sakina_hero_app_bar.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sakina_app/l10n/localization.dart';

import '../../../../core/theme/app_design.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/geometric_pattern.dart';
import '../../../../core/widgets/pressable.dart';
import 'package:sakina_app/features/duas/domain/azkar_category.dart';
import '../azkar_categories.dart';

/// The adhkar categories: morning and evening first, then the rest.
class AzkarScreen extends StatelessWidget {
  const AzkarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final categories = [
      for (final category in AzkarCategory.values)
        if (category != AzkarCategory.morning &&
            category != AzkarCategory.evening)
          category,
    ];
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    return SakinaHeroScaffold(
      title: l10n.mainNavigationShellMessage2,
      slivers: [
        // The screen reads right-to-left wherever it is shown.
        Directionality(
          textDirection: Directionality.of(context),
          child: SliverMainAxisGroup(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  AppSpacing.sm,
                  AppSpacing.page,
                  AppSpacing.ms,
                ),
                sliver: SliverList.list(
                  children: [
                    const _FeaturedCategory(
                      category: AzkarCategory.morning,
                      night: false,
                    ),
                    const SizedBox(height: AppSpacing.ms),
                    const _FeaturedCategory(
                      category: AzkarCategory.evening,
                      night: true,
                    ),
                    const SizedBox(height: AppSpacing.ms),
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.shield_moon_outlined),
                        title: Text(l10n.hisnTitle),
                        subtitle: Text(l10n.hisnEntrySubtitle),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push('/duas/hisn'),
                      ),
                    ),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  0,
                  AppSpacing.page,
                  AppSpacing.lg,
                ),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: AppSpacing.ms,
                    crossAxisSpacing: AppSpacing.ms,
                    mainAxisExtent: 72 + 44 * textScale,
                  ),
                  itemCount: categories.length,
                  itemBuilder: (context, index) =>
                      _CategoryCard(category: categories[index]),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

void _open(BuildContext context, AzkarCategory category) {
  context.push('/azkar/details', extra: {'categoryName': category.key});
}

/// Morning and evening adhkar: the two most used, shown large.
class _FeaturedCategory extends StatelessWidget {
  const _FeaturedCategory({required this.category, required this.night});

  final AzkarCategory category;

  /// Evening uses the deeper feature colour; morning the lighter gradient.
  final bool night;

  @override
  Widget build(BuildContext context) {
    final decor = SakinaDecor.of(context);
    final theme = Theme.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final title = category.title(l10nOf(context));

    return ClipRRect(
      borderRadius: AppRadius.hero,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: night ? decor.featureCard : null,
          gradient: night
              ? null
              : LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: decor.heroColors,
                ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: GeometricPattern(
                pattern: decor.pattern,
                color: decor.onFeature.withValues(alpha: 0.07),
              ),
            ),
            Pressable(
              onTap: () => _open(context, category),
              borderRadius: AppRadius.hero,
              semanticLabel: l10nOf(context).azkarScreenMessage11(title),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 96),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: decor.onFeature.withValues(alpha: 0.14),
                          borderRadius: AppRadius.card,
                        ),
                        child: Icon(
                          category.icon,
                          size: 28,
                          color: decor.onFeature,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: textScale > 1.2 ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: decor.onFeature,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: decor.onFeatureMuted,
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

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category});

  final AzkarCategory category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final title = category.title(l10nOf(context));

    return Pressable(
      onTap: () => _open(context, category),
      color: scheme.secondary,
      semanticLabel: l10nOf(context).azkarScreenMessage11(title),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.ms),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: AppRadius.controls,
              ),
              child: Icon(category.icon, size: 24, color: scheme.primary),
            ),
            const Spacer(),
            Text(
              title,
              maxLines: textScale > 1.2 ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                color: scheme.onSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
