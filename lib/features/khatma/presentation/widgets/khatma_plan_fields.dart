import 'package:flutter/material.dart';
import 'package:sakina_app/core/accessibility/digit_style.dart';
import 'package:sakina_app/core/feedback/feedback_service.dart';
import 'package:sakina_app/core/theme/app_design.dart';
import 'package:sakina_app/core/theme/app_radius.dart';
import 'package:sakina_app/core/theme/app_spacing.dart';
import 'package:sakina_app/core/widgets/pressable.dart';
import 'package:sakina_app/l10n/localization.dart';

import '../../domain/models/khatma_model.dart';
import '../khatma_labels.dart';
import 'labeled_row.dart';

/// A label, the current value, and a pair of buttons to raise or lower it.
class KhatmaStepperRow extends StatelessWidget {
  const KhatmaStepperRow({
    super.key,
    required this.label,
    required this.value,
    required this.increaseTooltip,
    required this.decreaseTooltip,
    required this.onIncrease,
    required this.onDecrease,
  });

  final String label;
  final String value;
  final String increaseTooltip;
  final String decreaseTooltip;

  /// Null at the end of the range.
  final VoidCallback? onIncrease;
  final VoidCallback? onDecrease;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color card = SakinaDecor.of(context).card;
    final BorderSide outline = BorderSide(
      color: scheme.outline.withValues(alpha: 0.6),
    );

    Widget button(String tooltip, IconData icon, VoidCallback? onPressed) {
      return IconButton(
        tooltip: tooltip,
        color: scheme.primary,
        onPressed: onPressed == null
            ? null
            : () {
                playFeedback(context, FeedbackEvent.selection);
                onPressed();
              },
        icon: Icon(icon, size: 20),
      );
    }

    return LabeledRow(
      children: [
        Text(
          label,
          style: theme.textTheme.titleMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          flex: 2,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.touchTarget,
            ),
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.xs,
              horizontal: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: card,
              borderRadius: AppRadius.controls,
              border: Border.fromBorderSide(outline),
            ),
            alignment: Alignment.center,
            // The value is announced when it changes.
            child: Semantics(
              liveRegion: true,
              child: Text(
                value,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.ms),
        DecoratedBox(
          decoration: BoxDecoration(
            color: card,
            border: Border.fromBorderSide(outline),
            borderRadius: AppRadius.pill,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              button(increaseTooltip, Icons.add, onIncrease),
              SizedBox(
                height: 24,
                child: VerticalDivider(width: 1, color: outline.color),
              ),
              button(decreaseTooltip, Icons.remove, onDecrease),
            ],
          ),
        ),
      ],
    );
  }
}

/// How many days the reading is spread over: one at a time, or a usual length
/// in one tap.
class KhatmaDaysField extends StatelessWidget {
  const KhatmaDaysField({
    super.key,
    required this.label,
    required this.days,
    required this.onChanged,
  });

  static const List<int> usual = [7, 10, 15, 30, 60];
  static const int max = 3650;

  final String label;
  final int days;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KhatmaStepperRow(
          label: label,
          value: context.digits(l10n.khatmaDays(days)),
          increaseTooltip: l10n.khatmaIncreaseDays,
          decreaseTooltip: l10n.khatmaDecreaseDays,
          onIncrease: days < max ? () => onChanged(days + 1) : null,
          onDecrease: days > 1 ? () => onChanged(days - 1) : null,
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final int length in usual)
              ChoiceChip(
                label: Text(context.digits(length)),
                tooltip: l10n.khatmaDays(length),
                selected: length == days,
                onSelected: (_) {
                  playFeedback(context, FeedbackEvent.selection);
                  onChanged(length);
                },
              ),
          ],
        ),
      ],
    );
  }
}

/// How much is read each day. Pages and hizbs are read whole; a juz can be
/// halved.
class KhatmaDailyAmountField extends StatelessWidget {
  const KhatmaDailyAmountField({
    super.key,
    required this.unit,
    required this.amount,
    required this.max,
    required this.onChanged,
    this.halves = true,
  });

  final KhatmaTrackingUnit unit;

  /// Whether half a juz can be chosen; a plan already counted in juz cannot
  /// be split.
  final bool halves;
  final double amount;
  final int max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final double step = halves && unit == KhatmaTrackingUnit.juz ? 0.5 : 1;
    final bool whole = amount == amount.roundToDouble();
    return KhatmaStepperRow(
      label: l10n.khatmaDurationScreenMessage17,
      value: context.digits(
        whole
            ? l10n.khatmaAmount(unit, amount.round())
            : '${amount.toStringAsFixed(1)} ${unit.arabicLabel}',
      ),
      increaseTooltip: l10n.khatmaIncreaseDaily,
      decreaseTooltip: l10n.khatmaDecreaseDaily,
      onIncrease: amount + step <= max ? () => onChanged(amount + step) : null,
      onDecrease: amount - step >= step ? () => onChanged(amount - step) : null,
    );
  }
}

/// The time of the daily reminder; opens the time picker.
class KhatmaReminderRow extends StatelessWidget {
  const KhatmaReminderRow({
    super.key,
    required this.time,
    required this.onChanged,
  });

  final TimeOfDay time;
  final ValueChanged<TimeOfDay> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return LabeledRow(
      children: [
        Text(
          l10nOf(context).khatmaDurationScreenMessage18,
          style: theme.textTheme.titleMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: AppSpacing.ms),
        Expanded(
          child: Pressable(
            scale: false,
            borderRadius: AppRadius.controls,
            onTap: () async {
              final TimeOfDay? picked = await showTimePicker(
                context: context,
                initialTime: time,
              );
              if (picked != null) onChanged(picked);
            },
            child: Container(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.touchTarget,
              ),
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.sm,
                horizontal: AppSpacing.md,
              ),
              decoration: BoxDecoration(
                color: SakinaDecor.of(context).card,
                borderRadius: AppRadius.controls,
                border: Border.all(
                  color: scheme.outline.withValues(alpha: 0.6),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.dateDigits(time.format(context)),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Icon(
                    Icons.schedule_rounded,
                    size: 20,
                    color: scheme.onSurfaceVariant,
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

/// The plan in one sentence: how much a day, and the day it ends.
class KhatmaPlanSummary extends StatelessWidget {
  const KhatmaPlanSummary({
    super.key,
    required this.unit,
    required this.units,
    required this.goalType,
    required this.durationDays,
    required this.dailyTarget,
    this.todayRead = false,
  });

  final KhatmaTrackingUnit unit;

  /// Units still to be read.
  final int units;
  final KhatmaGoalType goalType;

  /// Days to read them in; used by a plan by duration.
  final int durationDays;

  /// Units a day; used by a plan by daily amount.
  final double dailyTarget;

  /// The wird of the day is read, so the days start tomorrow.
  final bool todayRead;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final ThemeData theme = Theme.of(context);
    final int perDay = goalType == KhatmaGoalType.byDuration
        ? (units / durationDays).ceil()
        : dailyTarget.ceil();
    final int days = KhatmaModel.daysToFinish(
      units: units,
      goalType: goalType,
      durationDays: durationDays,
      dailyTarget: dailyTarget,
    );
    final DateTime now = DateTime.now();
    // Counted from the calendar, so a clock change cannot move the date.
    final DateTime last = DateTime(
      now.year,
      now.month,
      now.day + days - (todayRead ? 0 : 1),
    );
    return Container(
      padding: const EdgeInsets.all(AppSpacing.ms),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondary,
        borderRadius: AppRadius.controls,
      ),
      child: Semantics(
        liveRegion: true,
        child: Text(
          context.digits(
            l10n.khatmaPlanSummary(
              l10n.khatmaAmount(unit, perDay),
              context.dateDigits(
                MaterialLocalizations.of(context).formatShortDate(last),
              ),
            ),
          ),
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSecondary,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
