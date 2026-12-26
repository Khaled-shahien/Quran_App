import 'package:sakina_app/core/widgets/sakina_hero_app_bar.dart';
import 'package:sakina_app/core/theme/app_motion.dart';
import 'package:sakina_app/core/widgets/pressable.dart';
import 'package:sakina_app/core/theme/app_spacing.dart';
import 'package:sakina_app/core/feedback/feedback_service.dart';
import 'package:sakina_app/core/theme/app_radius.dart';
import 'package:sakina_app/core/theme/app_design.dart';
import 'package:sakina_app/l10n/localization.dart';
import 'package:flutter/material.dart';
import '../widgets/khatma_plan_fields.dart';
import '../widgets/labeled_row.dart';

import 'package:provider/provider.dart';
import '../../../onboarding/presentation/widgets/notification_permission_dialog.dart';
import '../providers/khatma_provider.dart';
import '../../domain/models/khatma_model.dart';

class KhatmaDurationScreen extends StatefulWidget {
  final String startMode;
  final int? startJuz;

  const KhatmaDurationScreen({
    super.key,
    required this.startMode,
    this.startJuz,
  });

  @override
  State<KhatmaDurationScreen> createState() => _KhatmaDurationScreenState();
}

class _KhatmaDurationScreenState extends State<KhatmaDurationScreen> {
  KhatmaGoalType _goalType = KhatmaGoalType.byDuration;
  KhatmaTrackingUnit _trackingUnit = KhatmaTrackingUnit.page;
  int _durationDays = 30;
  double _dailyTarget = 20;
  TimeOfDay _reminder = const TimeOfDay(hour: 8, minute: 0);

  int get _startJuz => (widget.startJuz ?? 1).clamp(1, 30);

  int _unitsFrom(KhatmaTrackingUnit unit) =>
      unit.totalUnits - unit.firstUnitOfJuz(_startJuz) + 1;

  /// The plan the choices describe. A day's wird is whole units, so half a
  /// juz is counted in hizbs, two to a juz.
  ({KhatmaTrackingUnit unit, double dailyTarget}) get _plan {
    if (_goalType == KhatmaGoalType.byDuration) {
      final double target = _unitsFrom(_trackingUnit) / _durationDays;
      return (unit: _trackingUnit, dailyTarget: target.clamp(1, 2000));
    }
    if (_trackingUnit == KhatmaTrackingUnit.juz &&
        _dailyTarget != _dailyTarget.roundToDouble()) {
      return (unit: KhatmaTrackingUnit.hizb, dailyTarget: _dailyTarget * 2);
    }
    return (unit: _trackingUnit, dailyTarget: _dailyTarget);
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = Theme.of(context).scaffoldBackgroundColor;
    final textColor = Theme.of(context).colorScheme.onSurfaceVariant;
    final cardColor = SakinaDecor.of(context).card;
    final dropdownTextColor = Theme.of(context).colorScheme.onSurface;

    return SakinaHeroScaffold(
      title: l10nOf(context).khatmaDurationScreenMessage1,
      backgroundColor: backgroundColor,
      // Scrolls when large text needs more room; the continue button stays
      // at the bottom when everything fits.
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Title text
                Text(
                  l10nOf(context).khatmaDurationScreenMessage2,
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(color: textColor),
                ),
                const SizedBox(height: 30),

                Directionality(
                  textDirection: Directionality.of(context),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildPlanTypeCard(
                          title: l10nOf(context).khatmaDurationScreenMessage3,
                          subtitle: l10nOf(
                            context,
                          ).khatmaDurationScreenMessage4,
                          active: _goalType == KhatmaGoalType.byDuration,
                          onTap: () {
                            setState(() {
                              _goalType = KhatmaGoalType.byDuration;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildPlanTypeCard(
                          title: l10nOf(context).khatmaDurationScreenMessage5,
                          subtitle: l10nOf(
                            context,
                          ).khatmaDurationScreenMessage6,
                          active: _goalType == KhatmaGoalType.byDailyAmount,
                          onTap: () {
                            setState(() {
                              _goalType = KhatmaGoalType.byDailyAmount;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                Directionality(
                  textDirection: Directionality.of(context),
                  child: LabeledRow(
                    children: [
                      Text(
                        l10nOf(context).khatmaDurationScreenMessage7,
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(color: textColor),
                      ),
                      const SizedBox(width: AppSpacing.ms),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.ms,
                          ),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: AppRadius.controls,
                            border: Border.all(
                              color: Theme.of(
                                context,
                              ).colorScheme.outline.withValues(alpha: 0.6),
                            ),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<KhatmaTrackingUnit>(
                              value: _trackingUnit,
                              icon: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(color: dropdownTextColor),
                              isExpanded: true,
                              items: [
                                DropdownMenuItem(
                                  value: KhatmaTrackingUnit.page,
                                  child: Text(
                                    l10nOf(
                                      context,
                                    ).khatmaDurationScreenMessage8,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: KhatmaTrackingUnit.hizb,
                                  child: Text(
                                    l10nOf(
                                      context,
                                    ).khatmaDurationScreenMessage9,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: KhatmaTrackingUnit.juz,
                                  child: Text(
                                    l10nOf(
                                      context,
                                    ).khatmaDurationScreenMessage10,
                                  ),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  if (val == _trackingUnit) return;
                                  setState(() {
                                    _trackingUnit = val;
                                    // One juz a day, in the chosen unit.
                                    _dailyTarget = switch (val) {
                                      KhatmaTrackingUnit.page => 20,
                                      KhatmaTrackingUnit.hizb => 2,
                                      KhatmaTrackingUnit.juz => 1,
                                    };
                                  });
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                if (_goalType == KhatmaGoalType.byDuration)
                  KhatmaDaysField(
                    label: l10nOf(context).khatmaDurationScreenMessage15,
                    days: _durationDays,
                    onChanged: (days) => setState(() => _durationDays = days),
                  )
                else
                  KhatmaDailyAmountField(
                    unit: _trackingUnit,
                    amount: _dailyTarget,
                    max: _unitsFrom(_trackingUnit),
                    onChanged: (amount) =>
                        setState(() => _dailyTarget = amount),
                  ),

                const SizedBox(height: 18),

                KhatmaReminderRow(
                  time: _reminder,
                  onChanged: (time) => setState(() => _reminder = time),
                ),

                const SizedBox(height: AppSpacing.ms),

                KhatmaPlanSummary(
                  unit: _plan.unit,
                  units: _unitsFrom(_plan.unit),
                  goalType: _goalType,
                  durationDays: _durationDays,
                  dailyTarget: _plan.dailyTarget,
                ),

                const Spacer(),

                const SizedBox(height: AppSpacing.lg),
                // Continue Button
                ElevatedButton(
                  onPressed: () async {
                    final provider = Provider.of<KhatmaProvider>(
                      context,
                      listen: false,
                    );

                    final plan = _plan;
                    final newKhatma = KhatmaModel(
                      id: DateTime.now().millisecondsSinceEpoch.toString(),
                      startMode: widget.startMode,
                      startJuz: _startJuz,
                      startUnit: plan.unit.firstUnitOfJuz(_startJuz),
                      startDate: DateTime.now(),
                      trackingUnit: plan.unit,
                      goalType: _goalType,
                      plannedDurationDays: _durationDays,
                      dailyTargetUnits: plan.dailyTarget,
                      completedUnits: 0,
                      reminderHour: _reminder.hour,
                      reminderMinute: _reminder.minute,
                    );

                    await provider.startNewKhatma(newKhatma);

                    if (!context.mounted) return;
                    // A plan's daily reminder needs the same one-time permission
                    // explanation as a first prayer location.
                    await promptForNotificationPermissionOnce(context);

                    if (!context.mounted) return;

                    playFeedback(context, FeedbackEvent.success);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          l10nOf(context).khatmaDurationScreenMessage13,
                        ),
                      ),
                    );
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  child: Text(l10nOf(context).khatmaDurationScreenMessage14),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlanTypeCard({
    required String title,
    required String subtitle,
    required bool active,
    required VoidCallback onTap,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: active,
      inMutuallyExclusiveGroup: true,
      child: Pressable(
        onTap: onTap,
        feedback: active ? null : FeedbackEvent.selection,
        borderRadius: AppRadius.controls,
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.base),
          curve: AppMotion.standard,
          padding: const EdgeInsets.all(AppSpacing.ms),
          decoration: BoxDecoration(
            color: active ? scheme.secondary : Colors.transparent,
            borderRadius: AppRadius.controls,
            border: Border.all(
              color: active ? scheme.primary : scheme.outlineVariant,
              width: active ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: active ? scheme.onSecondary : scheme.onSurface,
                      ),
                    ),
                  ),
                  // The chosen plan carries a tick as well as a colour.
                  if (active)
                    Icon(
                      Icons.check_circle_rounded,
                      size: 18,
                      color: scheme.primary,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(subtitle, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
