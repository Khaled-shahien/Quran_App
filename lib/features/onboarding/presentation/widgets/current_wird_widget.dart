import 'package:sakina_app/features/khatma/presentation/widgets/wird_portions_card.dart';
import 'package:sakina_app/core/accessibility/digit_style.dart';
import 'dart:async';
import 'package:sakina_app/l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/feedback/feedback_service.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/sakina_card.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../khatma/domain/models/completed_khatma.dart';
import '../../../khatma/domain/models/khatma_model.dart';
import '../../../khatma/domain/models/wird_reading_position.dart';
import '../../../khatma/domain/services/khatma_quran_locator.dart';
import '../../../prayers/presentation/providers/prayer_times_provider.dart';
import '../../../quran/domain/entities/surah_entity.dart';
import '../../../quran/domain/repositories/surah_repository.dart';
import 'package:provider/provider.dart';
import '../../../khatma/presentation/khatma_labels.dart';
import '../../../khatma/presentation/providers/khatma_provider.dart';
import '../../../khatma/presentation/widgets/finished_khatma_card.dart';
import '../../../khatma/presentation/widgets/khatma_plan_sheet.dart';

class _WirdPreviewData {
  final String ayahText;
  final String reference;

  const _WirdPreviewData({required this.ayahText, required this.reference});
}

class CurrentWirdWidget extends StatelessWidget {
  const CurrentWirdWidget({super.key});

  static final KhatmaQuranLocator _quranLocator = KhatmaQuranLocator();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TextTheme text = theme.textTheme;
    final Color textDark = scheme.onSurface;
    final Color dividerColor = scheme.outlineVariant;
    final Color primaryColor = scheme.primary;

    return Consumer<KhatmaProvider>(
      builder: (context, khatmaProvider, child) {
        final activeKhatma = khatmaProvider.activeKhatma;
        final WirdReadingPosition? savedPosition = activeKhatma == null
            ? null
            : khatmaProvider.savedWirdPositionFor(activeKhatma);

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: l10nOf(context).currentWirdWidgetMessage3,
                padding: const EdgeInsets.only(
                  top: AppSpacing.lg,
                  bottom: AppSpacing.ms,
                ),
              ),

              if (activeKhatma != null && activeKhatma.isCompleted) ...[
                FinishedKhatmaCard(khatma: CompletedKhatma.of(activeKhatma)),
                PastKhatmasButton(khatmas: khatmaProvider.completedKhatmas),
              ] else if (activeKhatma != null) ...[
                // Main Card
                SakinaCard(
                  child: Column(
                    children: [
                      // Top Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              l10nOf(context).currentWirdWidgetMessage4,
                              style: text.titleSmall,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.ms,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.secondary,
                              borderRadius: AppRadius.pill,
                            ),
                            child: Text(
                              l10nOf(context).khatmaLocationScreenMessage5(
                                context.digits(activeKhatma.currentJuz),
                              ),
                              style: text.labelMedium?.copyWith(
                                color: scheme.onSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Dynamic first ayah preview for current wird range.
                      _AnimatedWirdAyahPreview(
                        cacheKey:
                            '${activeKhatma.id}_'
                            '${activeKhatma.todayFromUnit}_'
                            '${activeKhatma.todayToUnit}',
                        textColor: textDark,
                        loader: () => _loadCurrentWirdPreview(
                          context: context,
                          khatma: activeKhatma,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Where the khatma started and how much is read a day.
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.xs,
                        children: [
                          Text(
                            l10nOf(context).currentWirdWidgetMessage5(
                              context.digits(
                                l10nOf(
                                  context,
                                ).khatmaStart(activeKhatma.startJuz),
                              ),
                            ),
                            style: text.labelLarge?.copyWith(
                              color: primaryColor,
                            ),
                          ),
                          Text(
                            l10nOf(context).khatmaPerDay(
                              context.digits(
                                l10nOf(context).khatmaAmount(
                                  activeKhatma.trackingUnit,
                                  activeKhatma.todayUnits,
                                ),
                              ),
                            ),
                            style: text.labelLarge?.copyWith(
                              color: primaryColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        l10nOf(context).currentWirdWidgetMessage7(
                          context.digits(activeKhatma.todayFromUnit),
                          context.digits(activeKhatma.todayToUnit),
                          activeKhatma.amountType,
                        ),
                        style: text.bodySmall,
                        textAlign: TextAlign.start,
                      ),
                      if (savedPosition != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Icon(
                              Icons.bookmark_rounded,
                              size: 16,
                              color: primaryColor,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: Text(
                                l10nOf(context).currentWirdWidgetMessage8,
                                style: text.labelMedium?.copyWith(
                                  color: primaryColor,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),

                      // Action Buttons
                      _WirdActions(
                        // Finished: the quieter of the two actions.
                        finished: OutlinedButton.icon(
                          onPressed: () => _finishWird(context, khatmaProvider),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.ms,
                            ),
                          ),
                          icon: const Icon(Icons.check_rounded, size: 20),
                          label: Text(
                            l10nOf(context).currentWirdWidgetMessage9,
                          ),
                        ),
                        // Read: the primary action.
                        read: FilledButton(
                          onPressed: () => _openWirdAtStart(
                            context: context,
                            khatma: activeKhatma,
                          ),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.ms,
                            ),
                          ),
                          child: Text(
                            l10nOf(context).currentWirdWidgetMessage10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // Khatma Details (Progress Section)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        l10nOf(context).appRouterMessage1,
                        style: text.titleSmall,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: l10nOf(context).khatmaEditPlan,
                          icon: const Icon(Icons.tune_rounded),
                          onPressed: () => showKhatmaPlanSheet(context),
                        ),
                        IconButton(
                          tooltip: l10nOf(context).currentWirdWidgetMessage11,
                          icon: Icon(
                            Icons.close_rounded,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: Text(
                                  l10nOf(context).currentWirdWidgetMessage11,
                                  style: const TextStyle(),
                                ),
                                content: Text(
                                  l10nOf(context).currentWirdWidgetMessage12,
                                  style: const TextStyle(),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: Text(l10nOf(context).khatmaKeep),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      khatmaProvider.cancelKhatma();
                                      Navigator.pop(context);
                                    },
                                    child: Text(
                                      l10nOf(
                                        context,
                                      ).currentWirdWidgetMessage14,
                                      style: TextStyle(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.error,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),

                // Progress Bar
                _KhatmaProgressBar(
                  progress: activeKhatma.progress,
                  fillColor: primaryColor,
                  trackColor: dividerColor,
                ),
                const SizedBox(height: AppSpacing.sm),

                // Progress Stats
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: AppSpacing.md,
                  children: [
                    Text(
                      context.digits(
                        l10nOf(context).khatmaRemaining(
                          l10nOf(context).khatmaAmount(
                            activeKhatma.trackingUnit,
                            activeKhatma.remainingUnits.ceil(),
                          ),
                        ),
                      ),
                      style: text.labelMedium,
                    ),
                    Text(
                      l10nOf(context).currentWirdWidgetMessage16(
                        context.digits(
                          (activeKhatma.progress * 100).toStringAsFixed(1),
                        ),
                      ),
                      style: text.labelMedium,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                WirdPortionsCard(khatma: activeKhatma),
              ] else ...[
                // Empty State (No Active Khatma)
                SakinaCard(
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
                          Icons.menu_book_rounded,
                          size: 30,
                          color: primaryColor,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        l10nOf(context).homeScreenMessage8,
                        textAlign: TextAlign.center,
                        style: text.titleMedium?.copyWith(
                          color: scheme.onSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        l10nOf(context).currentWirdWidgetMessage17,
                        style: text.bodyMedium?.copyWith(
                          color: scheme.onSecondary.withValues(alpha: 0.78),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        onPressed: () {
                          context.push('/khatma/location');
                        },
                        icon: const Icon(Icons.add_rounded, size: 20),
                        label: Text(l10nOf(context).currentWirdWidgetMessage18),
                      ),
                    ],
                  ),
                ),
                PastKhatmasButton(khatmas: khatmaProvider.completedKhatmas),
              ],
            ],
          ),
        );
      },
    );
  }

  /// Marks the wird as read, and offers to take it back: the button sits
  /// next to "Read the wird" and moves the whole plan.
  Future<void> _finishWird(
    BuildContext context,
    KhatmaProvider provider,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = l10nOf(context);
    final bool persist = MediaQuery.accessibleNavigationOf(context);
    final prefs = context.read<SharedPreferences?>();
    final prayerTimes = context.read<PrayerTimesProvider?>();
    await provider.markCurrentWirdAsFinished();
    if (context.mounted) playFeedback(context, FeedbackEvent.success);
    if (!messenger.mounted) return;
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            provider.activeKhatma?.isCompleted ?? false
                ? l10n.currentWirdWidgetMessage2
                : l10n.currentWirdWidgetMessage1,
          ),
          duration: const Duration(seconds: 6),
          persist: persist,
          action: SnackBarAction(
            label: l10n.currentWirdWidgetMessage13,
            onPressed: () async {
              await provider.undoLastWird();
              await replanWirdPortions(prefs, prayerTimes);
            },
          ),
        ),
      );
  }

  Future<void> _openWirdAtStart({
    required BuildContext context,
    required KhatmaModel khatma,
  }) async {
    final SurahRepository surahRepository = Provider.of<SurahRepository>(
      context,
      listen: false,
    );
    final KhatmaProvider khatmaProvider = Provider.of<KhatmaProvider>(
      context,
      listen: false,
    );
    final WirdReadingPosition? savedPosition = khatmaProvider
        .savedWirdPositionFor(khatma);

    final int targetSurahNumber;
    final int targetAyahNumber;
    if (savedPosition != null) {
      targetSurahNumber = savedPosition.surahNumber;
      targetAyahNumber = savedPosition.ayahNumber;
    } else {
      final KhatmaAyahPosition position = await _quranLocator
          .resolvePositionFromStoredOrUnit(khatma: khatma);
      targetSurahNumber = position.surahNumber;
      targetAyahNumber = position.ayahNumber;
    }

    final List<SurahEntity> surahs =
        (await surahRepository.getAllSurahs()).valueOrNull ??
        const <SurahEntity>[];
    if (surahs.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10nOf(context).homeScreenMessage19)),
      );
      return;
    }

    final SurahEntity targetSurah = surahs.firstWhere(
      (surah) => surah.number == targetSurahNumber,
      orElse: () => surahs.first,
    );

    if (!context.mounted) return;

    unawaited(
      context.push(
        '/quran/surah/${targetSurah.number}',
        extra: <String, dynamic>{
          'surah': targetSurah,
          'initialSurahNumber': targetSurahNumber,
          'initialAyahNumber': targetAyahNumber,
          'rangeTrackingUnit': khatma.trackingUnit.storageValue,
          'rangeFromUnit': khatma.todayFromUnit,
          'rangeToUnit': khatma.todayToUnit,
        },
      ),
    );
  }

  Future<_WirdPreviewData> _loadCurrentWirdPreview({
    required BuildContext context,
    required KhatmaModel khatma,
  }) async {
    final strings = l10nOf(context);
    final KhatmaAyahPosition position = await _quranLocator
        .resolvePositionFromStoredOrUnit(khatma: khatma);

    return _WirdPreviewData(
      ayahText: position.ayahText.isEmpty
          ? strings.currentWirdWidgetMessage19
          : position.ayahText,
      reference: strings.currentWirdWidgetMessage20(
        (position.surahName).toString(),
        (position.ayahNumber).toString(),
        (position.pageNumber).toString(),
      ),
    );
  }
}

class _KhatmaProgressBar extends StatelessWidget {
  final double progress;
  final Color fillColor;
  final Color trackColor;

  const _KhatmaProgressBar({
    required this.progress,
    required this.fillColor,
    required this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    final double safeProgress = progress.clamp(0.0, 1.0).toDouble();

    Widget buildBar(double value) {
      return ClipRRect(
        borderRadius: AppRadius.pill,
        child: LinearProgressIndicator(
          value: value,
          minHeight: 8,
          backgroundColor: trackColor,
          valueColor: AlwaysStoppedAnimation<Color>(fillColor),
        ),
      );
    }

    if (MediaQuery.of(context).disableAnimations) {
      return buildBar(safeProgress);
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: safeProgress),
      duration: AppMotion.slow,
      curve: AppMotion.enter,
      builder: (context, value, child) => buildBar(value),
    );
  }
}

class _AnimatedWirdAyahPreview extends StatefulWidget {
  final String cacheKey;
  final Color textColor;
  final Future<_WirdPreviewData> Function() loader;

  const _AnimatedWirdAyahPreview({
    required this.cacheKey,
    required this.textColor,
    required this.loader,
  });

  @override
  State<_AnimatedWirdAyahPreview> createState() =>
      _AnimatedWirdAyahPreviewState();
}

class _AnimatedWirdAyahPreviewState extends State<_AnimatedWirdAyahPreview> {
  _WirdPreviewData? _current;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant _AnimatedWirdAyahPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cacheKey != widget.cacheKey) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final _WirdPreviewData data = await widget.loader();
      if (!mounted) return;
      setState(() {
        _current = data;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final _WirdPreviewData display =
        _current ??
        _WirdPreviewData(
          ayahText: l10nOf(context).currentWirdWidgetMessage21,
          reference: '',
        );

    return Column(
      children: [
        AnimatedSwitcher(
          duration: AppMotion.medium,
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.06),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            );
          },
          child: Column(
            key: ValueKey<String>('${display.reference}_${display.ayahText}'),
            children: [
              Text(
                display.ayahText,
                style: AppTypography.script.copyWith(color: widget.textColor),
                textAlign: TextAlign.center,
              ),
              if (display.reference.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  display.reference,
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
        if (_isLoading && _current != null) ...[
          const SizedBox(height: 6),
          SizedBox(
            width: 48,
            child: LinearProgressIndicator(
              minHeight: 2,
              backgroundColor: Colors.transparent,
              color: widget.textColor.withValues(alpha: 0.45),
            ),
          ),
        ],
      ],
    );
  }
}

/// The two buttons of the wird: side by side, or one above the other when
/// large text would break their words.
class _WirdActions extends StatelessWidget {
  const _WirdActions({required this.finished, required this.read});

  final Widget finished;
  final Widget read;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [read, finished],
      );
    }
    return Row(
      spacing: AppSpacing.ms,
      children: [
        Expanded(child: finished),
        Expanded(child: read),
      ],
    );
  }
}
