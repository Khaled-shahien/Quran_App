import 'package:sakina_app/core/navigation/page_in_front.dart';
import 'package:sakina_app/core/services/location_access_service.dart';
import 'package:sakina_app/features/prayers/domain/entities/adhan_settings.dart';
import 'package:sakina_app/features/prayers/domain/iqama.dart';
import 'package:sakina_app/features/prayers/presentation/widgets/iqama_sheet.dart';
import 'package:go_router/go_router.dart';
import 'package:sakina_app/features/prayers/presentation/widgets/prayer_calculation_sheets.dart';
import 'package:sakina_app/core/widgets/sakina_hero_app_bar.dart';
import 'package:sakina_app/core/theme/app_motion.dart';
import 'package:sakina_app/core/theme/app_spacing.dart';
import 'package:sakina_app/core/widgets/geometric_pattern.dart';
import 'package:sakina_app/core/widgets/section_header.dart';
import 'package:sakina_app/core/widgets/status_view.dart';
import 'package:sakina_app/core/theme/app_radius.dart';
import 'package:sakina_app/core/theme/app_design.dart';
import 'package:sakina_app/core/accessibility/digit_style.dart';
import 'package:sakina_app/l10n/localization.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../l10n/app_localizations_ar.dart';
import 'prayer_location_dialog.dart';
import '../../../onboarding/presentation/widgets/notification_permission_dialog.dart';
import 'package:sakina_app/features/prayers/domain/night_times.dart';
import 'package:sakina_app/features/prayers/presentation/prayer_labels.dart';
import '../../domain/prayer_calculation_policy.dart';
import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'dart:async';
import '../../../../core/widgets/pulse_loader.dart';
import '../providers/prayer_times_provider.dart';
import '../widgets/exact_alarm_prompt.dart';

/// Prayer Times Screen
///
/// Displays prayer times for the current day with loading and error states
class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key});

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen>
    with WidgetsBindingObserver {
  late Timer _countdownTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Load only the location explicitly configured by the user.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final prayerProvider = Provider.of<PrayerTimesProvider>(
        context,
        listen: false,
      );
      unawaited(
        prayerProvider.fetchTodayForCurrentLocation().then((_) async {
          // Existing users who passed the notification prompt before the
          // exact-alarm request existed are asked here, once.
          if (mounted && prayerProvider.hasData) {
            await promptForExactAlarmsOnce(context);
          }
        }),
      );
    });

    // Update countdown every second
    _countdownTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      final provider = context.read<PrayerTimesProvider>();
      final loaded = provider.loadedDate;
      final now = context.read<PrayerTimesProvider>().locationNow;
      if (loaded != null &&
          (loaded.year != now.year ||
              loaded.month != now.month ||
              loaded.day != now.day)) {
        provider.refresh();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<PrayerTimesProvider>().refreshIfNeeded();
    }
  }

  AppLocalizations get l10n =>
      AppLocalizations.of(context) ?? AppLocalizationsAr();

  void _chooseLocation() =>
      showPrayerLocationDialog(context, context.read<PrayerTimesProvider>());

  Future<void> _useDeviceLocation() async {
    final provider = context.read<PrayerTimesProvider>();
    final ModalRoute<Object?>? page = ModalRoute.of(context);
    await provider.useDeviceLocation();
    if (!mounted) return;
    showDeviceLocationOutcome(context, provider);
    // A slow lookup may end after another page was opened.
    if (provider.hasData &&
        provider.lastLocationError == null &&
        isPageInFront(page)) {
      await promptForNotificationPermissionOnce(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SakinaHeroScaffold(
      title: l10n.prayerTitle,
      actions: [
        IconButton(
          tooltip: l10nOf(context).monthTableTitle,
          icon: const Icon(Icons.calendar_month_outlined),
          onPressed: () => context.push('/prayers/month'),
        ),
        IconButton(
          tooltip: l10nOf(context).practiceLogOpen,
          icon: const Icon(Icons.fact_check_outlined),
          onPressed: () => context.push('/prayers/log'),
        ),
        IconButton(
          tooltip: l10nOf(context).prayerTimesScreenMessage1,
          icon: const Icon(Icons.edit_location_alt_outlined),
          onPressed: _chooseLocation,
        ),
        IconButton(
          tooltip: l10nOf(context).prayerTimesScreenMessage2,
          icon: const Icon(Icons.my_location_rounded),
          onPressed: _useDeviceLocation,
        ),
      ],
      slivers: [
        // While Android would hold alerts until the screen is turned on.
        const SliverToBoxAdapter(child: ExactAlarmWarningCard()),
        SliverToBoxAdapter(
          child: Consumer<PrayerTimesProvider>(
            builder: (context, provider, _) {
              final String? place = provider.travelNotice;
              if (place == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: Card(
                  key: const Key('travel-notice'),
                  child: ListTile(
                    leading: const Icon(Icons.flight_land_rounded),
                    title: Text(l10nOf(context).travelNoticeTitle(place)),
                    subtitle: Text(l10nOf(context).travelNoticeBody),
                    trailing: TextButton(
                      onPressed: provider.dismissTravelNotice,
                      child: Text(l10nOf(context).travelNoticeDismiss),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Consumer<PrayerTimesProvider>(
          builder: (context, provider, child) {
            if (provider.isLoading) {
              return const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: PulseLoader(lines: 6)),
              );
            }

            // Without a place, "try again" leads nowhere: the ways to set one
            // stay, with what went wrong.
            final PrayerLocationException? refused = provider.lastLocationError;
            if (provider.hasError && refused == null) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: StatusView.error(
                  message: l10n.prayerLoadError,
                  detail: l10nOf(context).prayerTimesWidgetMessage1,
                  footnote:
                      provider.errorMessage ??
                      l10nOf(context).prayerTimesWidgetMessage3,
                  actionLabel: l10n.retry,
                  actionSemanticLabel: l10nOf(
                    context,
                  ).prayerTimesScreenMessage3,
                  onAction: provider.fetchTodayForCurrentLocation,
                ),
              );
            }

            if (provider.hasData) {
              return SliverToBoxAdapter(
                child: _buildPrayerTimesContent(provider),
              );
            }

            final LocationAccessStatus? access = refused?.access;
            final bool inSettings =
                access != null && (refused?.needsSettings ?? false);
            return SliverFillRemaining(
              hasScrollBody: false,
              child: StatusView(
                icon: Icons.location_on_outlined,
                message: l10n.choosePrayerLocation,
                detail:
                    refused?.message ??
                    l10nOf(context).permissionIntroLocationBody,
                actionIcon: inSettings
                    ? Icons.settings_outlined
                    : Icons.my_location_rounded,
                actionLabel: !inSettings
                    ? l10nOf(context).permissionIntroEnableLocation
                    : access == LocationAccessStatus.servicesDisabled
                    ? l10nOf(context).permissionIntroOpenLocationSettings
                    : l10nOf(context).permissionIntroOpenSettings,
                onAction: inSettings
                    ? () => LocationAccessService().openSettings(access)
                    : _useDeviceLocation,
                secondaryLabel: l10nOf(context).permissionIntroChooseCity,
                onSecondary: _chooseLocation,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildPrayerTimesContent(PrayerTimesProvider provider) {
    final prayerTimes = provider.getMainPrayerTimes();
    final now = provider.locationNow;
    final formattedDate = '${now.day}/${now.month}/${now.year}';
    final text = Theme.of(context).textTheme;

    // Scrolls with the page, under the collapsing header. What people open
    // the screen for comes first; how it was calculated comes after it.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.sm),
        _buildNextPrayerCard(),
        if (provider.suggestedMethod case final int suggested?)
          _MethodSuggestionCard(provider: provider, suggested: suggested),
        SectionHeader(
          title: l10n.todayPrayerTimes,
          trailing: Text(context.digits(formattedDate), style: text.bodySmall),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildPrayerTimesList(prayerTimes),
              if (provider.night case final night?) _NightTimesCard(night),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: Column(
            children: [
              Text(
                '${provider.locationLabel} • ${PrayerCalculationPolicy.methods[provider.selectedMethod]}',
                textAlign: TextAlign.center,
                style: text.titleSmall,
              ),
              Text(
                '${provider.prayerTimes?.timezone ?? ""} • ${provider.selectedCoordinates?.latitude.toStringAsFixed(4)}, ${provider.selectedCoordinates?.longitude.toStringAsFixed(4)}',
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
              if (provider.prayerTimes?.isCached == true)
                Text(
                  appL10n.prayerTimesScreenMessage6(
                    provider.prayerTimes!.isStale
                        ? appL10n.prayerTimesScreenMessage5
                        : appL10n.prayerTimesScreenMessage4,
                    provider.prayerTimes!.fetchedAt.toString(),
                  ),
                  textAlign: TextAlign.center,
                  style: text.bodySmall,
                ),
            ],
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              onPressed: provider.refresh,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(appL10n.prayerTimesScreenMessage7),
            ),
            TextButton.icon(
              onPressed: () =>
                  showPrayerCalculationExplanation(context, provider),
              icon: const Icon(Icons.help_outline_rounded, size: 18),
              label: Text(l10nOf(context).prayerExplainButton),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }

  Widget _buildNextPrayerCard() {
    final (:name, :time, :remaining) = _nextPrayerText();
    final decor = SakinaDecor.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: ClipRRect(
        borderRadius: AppRadius.hero,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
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
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                // The time goes under the name when large text leaves no
                // room beside it.
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.sm,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            appL10n.prayerTimesWidgetMessage6,
                            style: text.labelLarge?.copyWith(
                              color: decor.onFeatureMuted,
                            ),
                          ),
                          Text(
                            appL10n.prayerTimesScreenMessage8(name),
                            style: text.headlineMedium?.copyWith(
                              color: decor.onFeature,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.digits(time),
                            style: text.headlineSmall?.copyWith(
                              color: decor.onFeature,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            context.digits(remaining),
                            style: text.titleMedium?.copyWith(
                              color: decor.onFeatureMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrayerTimesList(Map<String, String> prayerTimes) {
    final arabicNames = {
      'Fajr': appL10n.prayerTimesWidgetMessage8,
      'Sunrise': appL10n.prayerTimesPerformanceProviderMessage1,
      'Dhuhr': appL10n.prayerTimesWidgetMessage9,
      'Asr': appL10n.prayerTimesWidgetMessage10,
      'Maghrib': appL10n.prayerTimesWidgetMessage11,
      'Isha': appL10n.prayerTimesWidgetMessage12,
    };

    final String currentPrayerName = _nextPrayerText().name;
    final IqamaSettings iqama = context.read<PrayerTimesProvider>().iqama;
    const prayers = {
      'Fajr': DailyPrayer.fajr,
      'Dhuhr': DailyPrayer.dhuhr,
      'Asr': DailyPrayer.asr,
      'Maghrib': DailyPrayer.maghrib,
      'Isha': DailyPrayer.isha,
    };

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: prayerTimes.length,
      itemBuilder: (context, index) {
        final entry = prayerTimes.entries.elementAt(index);
        final arabicName = arabicNames[entry.key] ?? entry.key;
        final isCurrentPrayer = arabicName == currentPrayerName;

        final DailyPrayer? prayer = prayers[entry.key];
        final String? iqamaTime = prayer == null || iqama.of(prayer) == 0
            ? null
            : addMinutesToClock(entry.value, iqama.of(prayer));
        return _prayerTimeTile(
          prayerName: arabicName,
          prayerTime: context.digits(entry.value),
          isNext: isCurrentPrayer,
          iqama: iqamaTime == null
              ? null
              : context.digits(l10nOf(context).iqamaLine(iqamaTime)),
        );
      },
    );
  }

  Widget _prayerTimeTile({
    required String prayerName,
    required String prayerTime,
    required bool isNext,
    String? iqama,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Semantics(
      selected: isNext,
      child: AnimatedContainer(
        duration: AppMotion.of(context, AppMotion.base),
        curve: AppMotion.standard,
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.ms,
        ),
        decoration: BoxDecoration(
          color: isNext ? scheme.secondary : SakinaDecor.of(context).card,
          borderRadius: AppRadius.controls,
          border: Border.all(
            color: isNext ? scheme.primary : scheme.outlineVariant,
            width: isNext ? 1.5 : 1,
          ),
        ),
        // Wraps the time under the name instead of overflowing at large text.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // The next prayer is marked by a dot as well as by colour.
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: isNext ? scheme.primary : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpacing.ms),
                Text(
                  prayerName,
                  style: text.titleMedium?.copyWith(
                    color: isNext ? scheme.onSecondary : scheme.onSurface,
                    fontWeight: isNext ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  prayerTime,
                  style: text.titleMedium?.copyWith(
                    color: isNext ? scheme.primary : scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (iqama != null)
                  Text(
                    iqama,
                    style: text.bodySmall?.copyWith(
                      color: isNext
                          ? scheme.onSecondary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  ({String name, String time, String remaining}) _nextPrayerText() {
    final next = context.read<PrayerTimesProvider>().nextPrayer;
    if (next == null) {
      return (
        name: appL10n.prayerTimesWidgetMessage13,
        time: '--:--',
        remaining: appL10n.prayerTimesScreenMessage9,
      );
    }
    return (
      name: next.name,
      time: appL10n.prayerClock(next.wallTime),
      remaining: appL10n.homeTimeLeft(appL10n.durationLeft(next.remaining)),
    );
  }
}

/// The middle of the night and the start of its last third.
class _NightTimesCard extends StatelessWidget {
  const _NightTimesCard(this.night);

  final NightTimes night;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final ThemeData theme = Theme.of(context);
    Widget time(String label, DateTime at) => MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          Text(
            context.digits(l10n.prayerClock(at)),
            style: theme.textTheme.titleMedium?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
    return Card(
      key: const Key('night-times'),
      margin: const EdgeInsets.only(top: AppSpacing.xs),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.nightlight_outlined,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.nightTimesTitle,
                    style: theme.textTheme.labelLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xl,
              runSpacing: AppSpacing.sm,
              children: [
                time(l10n.nightMiddle, night.middle),
                time(l10n.nightLastThird, night.lastThird),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Offers the method usually used in the user's country; nothing changes
/// unless they accept, and declining hides it for that country.
class _MethodSuggestionCard extends StatelessWidget {
  const _MethodSuggestionCard({
    required this.provider,
    required this.suggested,
  });

  final PrayerTimesProvider provider;
  final int suggested;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final ThemeData theme = Theme.of(context);
    final String current =
        PrayerCalculationPolicy.methods[provider.selectedMethod] ?? '';
    final String method = PrayerCalculationPolicy.methods[suggested] ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.xs,
        AppSpacing.page,
        AppSpacing.sm,
      ),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.methodSuggestionTitle(provider.locationCountryName ?? ''),
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.methodSuggestionBody(current, method),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: AppSpacing.sm,
                children: [
                  TextButton(
                    onPressed: provider.dismissMethodSuggestion,
                    child: Text(l10n.methodSuggestionDismiss),
                  ),
                  FilledButton(
                    onPressed: provider.acceptMethodSuggestion,
                    child: Text(l10n.methodSuggestionAccept(method)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
