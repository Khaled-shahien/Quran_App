import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakina_app/core/feedback/feedback_service.dart';
import 'package:sakina_app/core/theme/app_spacing.dart';
import 'package:sakina_app/features/prayers/presentation/providers/prayer_times_provider.dart';
import 'package:sakina_app/l10n/localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/khatma_model.dart';
import '../providers/khatma_provider.dart';
import 'khatma_plan_fields.dart';
import 'wird_portions_card.dart';

/// Changes the pace and the reminder of the khatma under way.
Future<void> showKhatmaPlanSheet(BuildContext context) {
  final KhatmaProvider provider = context.read<KhatmaProvider>();
  final KhatmaModel? khatma = provider.activeKhatma;
  if (khatma == null || khatma.isCompleted) return Future<void>.value();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _KhatmaPlanSheet(provider: provider, khatma: khatma),
  );
}

class _KhatmaPlanSheet extends StatefulWidget {
  const _KhatmaPlanSheet({required this.provider, required this.khatma});

  final KhatmaProvider provider;
  final KhatmaModel khatma;

  @override
  State<_KhatmaPlanSheet> createState() => _KhatmaPlanSheetState();
}

class _KhatmaPlanSheetState extends State<_KhatmaPlanSheet> {
  late KhatmaGoalType _goalType = widget.khatma.goalType;
  late TimeOfDay _reminder = TimeOfDay(
    hour: widget.khatma.reminderHour,
    minute: widget.khatma.reminderMinute,
  );

  int get _units => widget.khatma.remainingUnits.ceil();
  KhatmaTrackingUnit get _unit => widget.khatma.trackingUnit;

  /// Both start from the present pace, so switching between them shows the
  /// same plan in the other terms.
  late int _days = KhatmaModel.daysToFinish(
    units: _units,
    goalType: widget.khatma.goalType,
    durationDays: widget.khatma.daysToCome,
    dailyTarget: widget.khatma.dailyTargetUnits,
  );
  late double _amount = widget.khatma.recommendedDailyTarget
      .ceilToDouble()
      .clamp(1, _units.toDouble());

  Future<void> _save() async {
    final bool byDuration = _goalType == KhatmaGoalType.byDuration;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final String saved = l10nOf(context).khatmaPlanSaved;
    final prefs = context.read<SharedPreferences?>();
    final prayerTimes = context.read<PrayerTimesProvider?>();
    playFeedback(context, FeedbackEvent.success);
    Navigator.of(context).pop();
    await widget.provider.updatePlan(
      daysLeft: byDuration ? _days : null,
      dailyTargetUnits: byDuration ? null : _amount,
      reminder: _reminder,
    );
    await replanWirdPortions(prefs, prayerTimes);
    if (messenger == null || !messenger.mounted) return;
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(saved)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final ThemeData theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.khatmaEditPlan, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.khatmaEditHelp, style: theme.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.md),
            SegmentedButton<KhatmaGoalType>(
              segments: [
                ButtonSegment(
                  value: KhatmaGoalType.byDuration,
                  label: Text(l10n.khatmaDurationScreenMessage3),
                ),
                ButtonSegment(
                  value: KhatmaGoalType.byDailyAmount,
                  label: Text(l10n.khatmaDurationScreenMessage5),
                ),
              ],
              selected: {_goalType},
              onSelectionChanged: (choice) =>
                  setState(() => _goalType = choice.first),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_goalType == KhatmaGoalType.byDuration)
              KhatmaDaysField(
                label: l10n.khatmaDaysLeft,
                days: _days,
                onChanged: (days) => setState(() => _days = days),
              )
            else
              KhatmaDailyAmountField(
                halves: false,
                unit: _unit,
                amount: _amount,
                max: _units,
                onChanged: (amount) => setState(() => _amount = amount),
              ),
            const SizedBox(height: AppSpacing.md),
            KhatmaReminderRow(
              time: _reminder,
              onChanged: (time) => setState(() => _reminder = time),
            ),
            const SizedBox(height: AppSpacing.md),
            KhatmaPlanSummary(
              unit: _unit,
              units: _units,
              goalType: _goalType,
              durationDays: _days,
              dailyTarget: _amount,
              todayRead: widget.khatma.isTodayRead,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(onPressed: _save, child: Text(l10n.khatmaSavePlan)),
          ],
        ),
      ),
    );
  }
}
