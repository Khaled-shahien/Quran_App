import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakina_app/l10n/localization.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/sakina_hero_app_bar.dart';
import '../../domain/entities/sira_entities.dart';
import '../../domain/entities/sira_item.dart';
import '../providers/sira_favorites_controller.dart';
import '../widgets/sira_widgets.dart';
import 'battles_screen.dart' show BattleCard;
import 'companions_screen.dart' show CompanionCard;

/// The battles and companions the reader saved, newest first. Opened from
/// the section's hub only.
class SiraSavedScreen extends StatelessWidget {
  const SiraSavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    return SiraCatalogGate(
      title: l10n.siraSavedTitle,
      builder: (context, catalog) {
        final SiraFavoritesController favorites = context
            .watch<SiraFavoritesController>();
        // Saved ids that are no longer in the catalog are skipped.
        final List<Widget> cards = <Widget>[
          for (final SiraItemKey item in favorites.items)
            if (_cardFor(catalog, item) case final Widget card)
              _Removable(item: item, child: card),
        ];
        return SakinaHeroScaffold(
          title: l10n.siraSavedTitle,
          slivers: <Widget>[
            if (cards.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.bookmarks_outlined,
                  message: l10n.siraSavedEmpty,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.all(AppSpacing.page),
                sliver: SliverList.separated(
                  itemCount: cards.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.ms),
                  itemBuilder: (_, index) => cards[index],
                ),
              ),
          ],
        );
      },
    );
  }
}

Widget? _cardFor(SiraCatalog catalog, SiraItemKey item) => switch (item.kind) {
  SiraKind.battle => switch (catalog.battle(item.id)) {
    final Battle b => BattleCard(battle: b),
    null => null,
  },
  SiraKind.companion => switch (catalog.companion(item.id)) {
    final Companion c => CompanionCard(companion: c),
    null => null,
  },
};

/// A saved card with a button that removes it from the list.
class _Removable extends StatelessWidget {
  const _Removable({required this.item, required this.child});

  final SiraItemKey item;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Expanded(child: child),
      IconButton(
        tooltip: l10nOf(context).siraUnsave,
        icon: const Icon(Icons.bookmark_remove_outlined),
        onPressed: () => context.read<SiraFavoritesController>().remove(item),
      ),
    ],
  );
}
