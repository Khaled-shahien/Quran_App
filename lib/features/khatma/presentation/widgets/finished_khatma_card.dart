import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sakina_app/core/accessibility/digit_style.dart';
import 'package:sakina_app/core/theme/app_spacing.dart';
import 'package:sakina_app/core/widgets/sakina_card.dart';
import 'package:sakina_app/l10n/localization.dart';

import '../../domain/models/completed_khatma.dart';
import '../khatma_labels.dart';

String _period(BuildContext context, CompletedKhatma khatma) {
  final l10n = l10nOf(context);
  final m = MaterialLocalizations.of(context);
  return context.digits(
    l10n.khatmaFinishedPeriod(
      context.dateDigits(m.formatShortDate(khatma.startedOn)),
      context.dateDigits(m.formatShortDate(khatma.finishedOn)),
      l10n.khatmaDays(khatma.days),
    ),
  );
}

/// Takes the place of the wird once the khatma is read to the end.
class FinishedKhatmaCard extends StatelessWidget {
  const FinishedKhatmaCard({super.key, required this.khatma});

  /// Null when the plan was finished in a version that kept no dates.
  final CompletedKhatma? khatma;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final CompletedKhatma? finished = khatma;
    return SakinaCard(
      key: const Key('finished-khatma'),
      tone: SakinaCardTone.tinted,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.auto_stories_rounded,
              size: 30,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            l10n.khatmaFinishedTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              color: scheme.onSecondary,
            ),
          ),
          if (finished != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              _period(context, finished),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSecondary.withValues(alpha: 0.78),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: () => context.push('/khatma/location'),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: Text(l10n.currentWirdWidgetMessage18),
          ),
        ],
      ),
    );
  }
}

/// Opens the list of khatmas read to the end; hidden while there is none.
class PastKhatmasButton extends StatelessWidget {
  const PastKhatmasButton({super.key, required this.khatmas});

  final List<CompletedKhatma> khatmas;

  @override
  Widget build(BuildContext context) {
    if (khatmas.isEmpty) return const SizedBox.shrink();
    final l10n = l10nOf(context);
    return TextButton.icon(
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _PastKhatmas(khatmas: khatmas),
      ),
      icon: const Icon(Icons.history_rounded, size: 20),
      label: Text(context.digits('${l10n.khatmaPast} (${khatmas.length})')),
    );
  }
}

class _PastKhatmas extends StatelessWidget {
  const _PastKhatmas({required this.khatmas});

  final List<CompletedKhatma> khatmas;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Text(
              l10n.khatmaPast,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final khatma in khatmas)
                  ListTile(
                    leading: const Icon(Icons.auto_stories_outlined),
                    title: Text(_period(context, khatma)),
                    subtitle: Text(
                      l10n.currentWirdWidgetMessage5(
                        context.digits(l10n.khatmaStart(khatma.startJuz)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ),
    );
  }
}
