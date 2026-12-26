part of '../home_screen.dart';

/// Khatma wird sheet and the actions that open a wird or a saved bookmark.
extension _HomeWirdActions on _HomeScreenState {
  void _showKhatmaWirdSheet({required bool showCompleted}) {
    final khatmaProvider = Provider.of<KhatmaProvider>(context, listen: false);
    final activeKhatma = khatmaProvider.activeKhatma;

    if (activeKhatma == null) {
      _showFeatureMessage(appL10n.homeScreenMessage8);
      return;
    }

    final int completed = activeKhatma.completedWirds.length;
    final ahead = activeKhatma.wirdsAhead;
    final int remaining = ahead.length;
    final DateTime now = DateTime.now();
    final List<KhatmaCompletedWird> completedWirds = activeKhatma
        .completedWirds
        .reversed
        .toList();
    final int count = showCompleted ? completedWirds.length : remaining;
    final String title;
    if (showCompleted) {
      title = appL10n.homeScreenMessage9;
    } else {
      title = appL10n.homeScreenMessage10;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  showCompleted
                      ? l10nOf(
                          context,
                        ).homeScreenMessage11(context.digits(completed))
                      : l10nOf(
                          context,
                        ).homeScreenMessage12(context.digits(remaining)),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: AppSpacing.ms),
                if (count == 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.lg,
                    ),
                    child: Text(
                      showCompleted
                          ? l10nOf(context).homeScreenMessage13
                          : l10nOf(context).homeScreenMessage14,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(
                          context,
                        ).colorScheme.primary.withValues(alpha: 0.7),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: count,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        if (showCompleted) {
                          final KhatmaCompletedWird wird =
                              completedWirds[index];
                          final DateTime at = wird.completedAt;
                          final String dateLabel =
                              '${at.year}/${at.month.toString().padLeft(2, '0')}/'
                              '${at.day.toString().padLeft(2, '0')}';
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              l10nOf(context).homeScreenMessage15(
                                context.digits(wird.fromUnit),
                                context.digits(wird.toUnit),
                                activeKhatma.amountType,
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              textAlign: TextAlign.start,
                            ),
                            subtitle: Text(
                              l10nOf(
                                context,
                              ).homeScreenMessage16(context.digits(dateLabel)),
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.primary.withValues(alpha: 0.65),
                              ),
                              textAlign: TextAlign.start,
                            ),
                            leading: Icon(
                              Icons.open_in_new,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              _openWirdFromUnit(
                                khatma: activeKhatma,
                                unitIndex: wird.fromUnit,
                              );
                            },
                          );
                        }

                        final wird = ahead[index];
                        final int daysAhead =
                            index + (activeKhatma.isTodayRead ? 1 : 0);
                        final DateTime day = DateTime(
                          now.year,
                          now.month,
                          now.day + daysAhead,
                        );
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            l10nOf(context).homeScreenMessage15(
                              context.digits(wird.fromUnit),
                              context.digits(wird.toUnit),
                              activeKhatma.amountType,
                            ),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            textAlign: TextAlign.start,
                          ),
                          subtitle: Text(
                            daysAhead == 0
                                ? l10nOf(context).practiceLogToday
                                : context.dateDigits(
                                    MaterialLocalizations.of(
                                      context,
                                    ).formatMediumDate(day),
                                  ),
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: 0.65),
                            ),
                            textAlign: TextAlign.start,
                          ),
                          leading: Icon(
                            Icons.schedule,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openWirdFromUnit({
    required KhatmaModel khatma,
    required int unitIndex,
  }) async {
    final SurahRepository surahRepository = Provider.of<SurahRepository>(
      context,
      listen: false,
    );
    final position = await _quranLocator.resolveStartPosition(
      trackingUnit: khatma.trackingUnit,
      unitIndex: unitIndex,
    );

    final List<SurahEntity> surahs =
        (await surahRepository.getAllSurahs()).valueOrNull ??
        const <SurahEntity>[];
    if (surahs.isEmpty) {
      if (!mounted) return;
      _showFeatureMessage(appL10n.homeScreenMessage19);
      return;
    }

    final SurahEntity targetSurah = surahs.firstWhere(
      (surah) => surah.number == position.surahNumber,
      orElse: () => surahs.first,
    );

    if (!mounted) return;

    unawaited(
      context.push(
        '/quran/surah/${targetSurah.number}',
        extra: <String, dynamic>{
          'surah': targetSurah,
          'initialSurahNumber': position.surahNumber,
          'initialAyahNumber': position.ayahNumber,
          'rangeTrackingUnit': khatma.trackingUnit.storageValue,
          'rangeFromUnit': unitIndex,
          'rangeToUnit': khatma.todayToUnit < unitIndex
              ? unitIndex
              : khatma.todayToUnit,
        },
      ),
    );
  }

  Future<void> _openSavedBookmark() async {
    final bookmarkProvider = Provider.of<BookmarkProvider>(
      context,
      listen: false,
    );

    if (!bookmarkProvider.hasBookmark) {
      _showFeatureMessage(appL10n.homeScreenMessage20);
      unawaited(context.push('/quran'));
      return;
    }

    final int? surahNumber = bookmarkProvider.surahNumber;
    if (surahNumber == null) {
      _showFeatureMessage(appL10n.homeScreenMessage21);
      return;
    }

    try {
      final SurahRepository surahRepository = Provider.of<SurahRepository>(
        context,
        listen: false,
      );
      final List<SurahEntity> surahs =
          (await surahRepository.getAllSurahs()).valueOrNull ??
          const <SurahEntity>[];

      final SurahEntity? targetSurah = surahs
          .where((surah) => surah.number == surahNumber)
          .cast<SurahEntity?>()
          .firstWhere((surah) => surah != null, orElse: () => null);

      if (!mounted) return;

      if (targetSurah == null) {
        _showFeatureMessage(appL10n.homeScreenMessage22);
        unawaited(context.push('/quran'));
        return;
      }

      unawaited(
        context.push(
          '/quran/surah/$surahNumber',
          // Open at the bookmark itself, not where reading last stopped.
          extra: <String, dynamic>{'surah': targetSurah, 'openBookmark': true},
        ),
      );
    } catch (_) {
      if (!mounted) return;
      _showFeatureMessage(appL10n.homeScreenMessage23);
    }
  }
}
