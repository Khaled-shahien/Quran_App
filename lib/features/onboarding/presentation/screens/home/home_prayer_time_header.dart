part of '../home_screen.dart';

class _PrayerTimeHeader extends StatelessWidget {
  const _PrayerTimeHeader();

  static Widget _oneLine(String text, TextStyle? style) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, style: style),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = l10nOf(context);
    final decor = SakinaDecor.of(context);
    final onPrimary = decor.onFeature;

    return Consumer<PrayerTimesProvider>(
      builder: (context, provider, child) {
        final next = provider.nextPrayer;
        final String title;
        final String? countdown;
        final String? at;
        if (next != null) {
          title = next.name;
          countdown = l10n.homeTimeLeft(
            context.digits(l10n.durationLeft(next.remaining)),
          );
          at = l10n.homeAtTime(
            context.digits(appL10n.prayerClock(next.wallTime)),
          );
        } else {
          title = provider.needsLocation
              ? l10n.choosePrayerLocation
              : l10n.prayerTimesWidgetMessage4;
          countdown = null;
          at = null;
        }

        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: decor.heroColors,
            ),
          ),
          child: Stack(
            children: [
              // Faint geometric ornament in the chosen design's style.
              Positioned.fill(
                child: GeometricPattern(
                  pattern: decor.pattern,
                  color: onPrimary.withValues(alpha: 0.08),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  // The whole header opens the full prayer times.
                  onTap: () => context.push('/prayers'),
                  child: Semantics(
                    button: true,
                    label: next == null
                        ? title
                        : l10n.homeNextPrayerSemantics(
                            next.name,
                            context.digits(l10n.durationLeft(next.remaining)),
                            context.digits(appL10n.prayerClock(next.wallTime)),
                          ),
                    excludeSemantics: true,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        // Bottom space keeps clear of the collapsing app title.
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          56,
                          AppSpacing.lg,
                          52,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.homeNextPrayer,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: onPrimary.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            // The next prayer keeps to one line, however long
                            // ("Fajr tomorrow"): the header has no room for a
                            // second one. A sentence wraps.
                            if (next != null)
                              _oneLine(
                                title,
                                theme.textTheme.displaySmall?.copyWith(
                                  color: onPrimary,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              )
                            else
                              Text(
                                title,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: onPrimary,
                                  fontWeight: FontWeight.w800,
                                  // Tight, so a long prompt still fits the
                                  // header at large text.
                                  height: 1.2,
                                ),
                              ),
                            if (countdown != null)
                              _oneLine(
                                countdown,
                                theme.textTheme.titleMedium?.copyWith(
                                  color: onPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            if (at != null) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                '$at • ${provider.locationLabel}',
                                // A long place name may not push the text
                                // under the app title.
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: onPrimary.withValues(alpha: 0.85),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
