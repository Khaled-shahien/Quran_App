import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sakina_app/features/khatma/domain/services/wird_portions.dart';
import 'package:sakina_app/features/prayers/domain/entities/adhan_settings.dart';
import 'package:sakina_app/l10n/localization.dart';
import 'package:flutter/material.dart';
import 'dart:developer' as developer;
import 'dart:math' as math;
import 'package:sakina_app/core/result/result.dart';
import '../../domain/models/completed_khatma.dart';
import '../../domain/models/khatma_model.dart';
import '../../domain/models/wird_reading_position.dart';
import '../../data/repositories/khatma_repository.dart';
import '../../domain/services/khatma_reminder_service.dart';
import '../../data/services/local_khatma_reminder_service.dart';
import '../../domain/services/khatma_quran_locator.dart';

class KhatmaProvider extends ChangeNotifier {
  static const int _khatmaReminderNotificationId = 1205;

  final KhatmaRepository repository;
  final KhatmaReminderService _reminderService;
  final KhatmaQuranLocator _quranLocator;
  KhatmaModel? _activeKhatma;
  WirdReadingPosition? _savedWirdPosition;
  List<CompletedKhatma> _completed = const [];

  /// The plan and place before the wird last marked as read.
  ({KhatmaModel khatma, WirdReadingPosition? position})? _beforeLastWird;

  KhatmaProvider({
    required this.repository,
    KhatmaReminderService? reminderService,
    KhatmaQuranLocator? quranLocator,
  }) : _reminderService = reminderService ?? LocalKhatmaReminderService(),
       _quranLocator = quranLocator ?? KhatmaQuranLocator() {
    _loadActiveKhatma();
  }

  KhatmaModel? get activeKhatma => _activeKhatma;
  bool get hasActiveKhatma => _activeKhatma != null;

  double get progressValue => _activeKhatma?.progress ?? 0;

  WirdReadingPosition? get savedWirdPosition {
    final KhatmaModel? khatma = _activeKhatma;
    if (khatma == null) return null;
    return savedWirdPositionFor(khatma);
  }

  /// Khatmas read to the end, the latest first.
  List<CompletedKhatma> get completedKhatmas => _completed;

  /// Persistence failures keep the in-memory plan usable and are logged; the
  /// next successful save writes the full current state again.
  T? _logFailure<T>(Result<T> result) {
    switch (result) {
      case Success(:final value):
        return value;
      case Err(:final failure):
        developer.log(
          'Khatma persistence failed',
          name: 'sakina_app.khatma',
          level: 1000,
          error: failure.cause,
        );
        return null;
    }
  }

  void _loadActiveKhatma() {
    _activeKhatma = _logFailure<KhatmaModel?>(repository.getActiveKhatma());
    _savedWirdPosition = _logFailure<WirdReadingPosition?>(
      repository.getSavedWirdPosition(),
    );
    _completed = _logFailure(repository.getCompletedKhatmas()) ?? const [];
    // A khatma finished before the list existed joins it here.
    final KhatmaModel? active = _activeKhatma;
    if (active != null) unawaited(_recordCompleted(active));
    notifyListeners();
  }

  /// Adds [khatma] to the finished ones, or takes it out when it is not (or
  /// no longer) finished.
  Future<void> _recordCompleted(KhatmaModel khatma) async {
    final CompletedKhatma? entry = CompletedKhatma.of(khatma);
    final bool known = _completed.any((k) => k.id == khatma.id);
    if (known == (entry != null)) return;
    _completed = [?entry, ..._completed.where((k) => k.id != khatma.id)];
    _logFailure(await repository.saveCompletedKhatmas(_completed));
  }

  WirdReadingPosition? savedWirdPositionFor(KhatmaModel khatma) {
    final WirdReadingPosition? position = _savedWirdPosition;
    if (position == null || !position.matchesCurrentWird(khatma)) {
      return null;
    }
    return position;
  }

  Future<void> startNewKhatma(KhatmaModel khatma) async {
    _beforeLastWird = null;
    final KhatmaAyahPosition startPosition = await _quranLocator
        .resolveStartPosition(
          trackingUnit: khatma.trackingUnit,
          unitIndex: khatma.todayFromUnit,
        );

    final KhatmaModel enriched = khatma.copyWith(
      nextSurahNumber: startPosition.surahNumber,
      nextAyahNumber: startPosition.ayahNumber,
      nextPageNumber: startPosition.pageNumber,
    );

    _logFailure(await repository.clearWirdPosition());
    _savedWirdPosition = null;
    _logFailure(await repository.saveKhatma(enriched));
    _activeKhatma = enriched;
    await _scheduleKhatmaReminder(enriched);
    notifyListeners();
  }

  Future<bool> saveWirdPosition({
    required String trackingUnitValue,
    required int fromUnit,
    required int toUnit,
    required int surahNumber,
    required int ayahNumber,
    required int pageNumber,
    required int pageIndex,
  }) async {
    final KhatmaModel? khatma = _activeKhatma;
    if (khatma == null || khatma.isCompleted) return false;

    final WirdReadingPosition position = WirdReadingPosition(
      khatmaId: khatma.id,
      trackingUnit: KhatmaTrackingUnitX.fromStorage(trackingUnitValue),
      fromUnit: fromUnit,
      toUnit: toUnit,
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      pageNumber: pageNumber,
      pageIndex: pageIndex,
      savedAt: DateTime.now(),
    );

    if (!position.matchesCurrentWird(khatma)) {
      return false;
    }

    _logFailure(await repository.saveWirdPosition(position));
    _savedWirdPosition = position;
    notifyListeners();
    return true;
  }

  Future<void> markCurrentWirdAsFinished() async {
    final KhatmaModel? current = _activeKhatma;
    if (current == null || current.isCompleted) return;
    _beforeLastWird = (khatma: current, position: savedWirdPosition);
    final DateTime markedOn = DateTime.now();
    final bool portions =
        (await SharedPreferences.getInstance()).getBool(wirdAfterPrayersKey) ??
        false;
    for (final p in portions ? DailyPrayer.values : const <DailyPrayer>[]) {
      try {
        await _reminderService.cancelReminder(
          wirdPortionNotificationId(markedOn, p),
        );
      } catch (_) {
        // A reminder that cannot be cancelled does not block the progress.
      }
    }

    final double readUnits = math.max(
      1,
      current.recommendedDailyTarget.ceilToDouble(),
    );
    final int completedFrom = current.todayFromUnit;
    final int completedTo = current.todayToUnit;

    final double nextCompleted = (current.completedUnits + readUnits).clamp(
      0,
      current.plannedUnits.toDouble(),
    );

    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final List<KhatmaDailyLog> nextLogs = List<KhatmaDailyLog>.from(
      current.dailyLogs,
    );

    final int existingIndex = nextLogs.indexWhere(
      (log) =>
          log.date.year == today.year &&
          log.date.month == today.month &&
          log.date.day == today.day,
    );

    if (existingIndex >= 0) {
      final KhatmaDailyLog existing = nextLogs[existingIndex];
      nextLogs[existingIndex] = KhatmaDailyLog(
        date: existing.date,
        unitsRead: existing.unitsRead + readUnits,
      );
    } else {
      nextLogs.add(KhatmaDailyLog(date: now, unitsRead: readUnits));
    }

    final List<KhatmaCompletedWird> nextCompletedWirds =
        List<KhatmaCompletedWird>.from(current.completedWirds)..add(
          KhatmaCompletedWird(
            fromUnit: completedFrom,
            toUnit: completedTo,
            completedAt: now,
          ),
        );

    final bool completed = nextCompleted >= current.plannedUnits;
    KhatmaAyahPosition nextPosition;
    if (completed) {
      nextPosition = await _quranLocator.resolveLastAyah();
    } else {
      final int nextUnit = (completedTo + 1).clamp(1, current.totalUnits);
      nextPosition = await _quranLocator.resolveStartPosition(
        trackingUnit: current.trackingUnit,
        unitIndex: nextUnit,
      );
    }

    final KhatmaModel updatedKhatma = current.copyWith(
      completedUnits: nextCompleted,
      isCompleted: completed,
      nextSurahNumber: nextPosition.surahNumber,
      nextAyahNumber: nextPosition.ayahNumber,
      nextPageNumber: nextPosition.pageNumber,
      dailyLogs: nextLogs,
      completedWirds: nextCompletedWirds,
    );

    _logFailure(await repository.saveKhatma(updatedKhatma));
    _logFailure(await repository.clearWirdPosition());
    _activeKhatma = updatedKhatma;
    _savedWirdPosition = null;
    await _recordCompleted(updatedKhatma);

    // The reminder text names the current range, so it moves with the plan.
    await _scheduleKhatmaReminder(updatedKhatma);

    notifyListeners();
  }

  /// Takes back the wird last marked as read, with the place saved in it.
  Future<void> undoLastWird() async {
    final before = _beforeLastWird;
    if (before == null || before.khatma.id != _activeKhatma?.id) return;
    _beforeLastWird = null;
    _logFailure(await repository.saveKhatma(before.khatma));
    _activeKhatma = before.khatma;
    final WirdReadingPosition? position = before.position;
    if (position != null) {
      _logFailure(await repository.saveWirdPosition(position));
      _savedWirdPosition = position;
    }
    await _recordCompleted(before.khatma);
    await _scheduleKhatmaReminder(before.khatma);
    notifyListeners();
  }

  /// Changes how the rest of the khatma is read; what was read stays.
  /// [daysLeft] counts from today, or from tomorrow once the wird of the day
  /// is read. Give it for a plan by duration, or
  /// [dailyTargetUnits] for a plan by daily amount.
  Future<void> updatePlan({
    int? daysLeft,
    double? dailyTargetUnits,
    required TimeOfDay reminder,
  }) async {
    final KhatmaModel? current = _activeKhatma;
    if (current == null || current.isCompleted) return;
    assert((daysLeft == null) != (dailyTargetUnits == null));

    final KhatmaModel updated;
    if (daysLeft != null) {
      final int days = daysLeft.clamp(1, 3650);
      updated = current.copyWith(
        goalType: KhatmaGoalType.byDuration,
        plannedDurationDays:
            current.daysSinceStart + days + (current.isTodayRead ? 1 : 0),
        dailyTargetUnits: math.max(1, current.remainingUnits / days),
        reminderHour: reminder.hour,
        reminderMinute: reminder.minute,
      );
    } else {
      updated = current.copyWith(
        goalType: KhatmaGoalType.byDailyAmount,
        dailyTargetUnits: dailyTargetUnits!.clamp(1, 604),
        reminderHour: reminder.hour,
        reminderMinute: reminder.minute,
      );
    }
    _beforeLastWird = null;
    _logFailure(await repository.saveKhatma(updated));
    _activeKhatma = updated;
    await _scheduleKhatmaReminder(updated);
    notifyListeners();
  }

  Future<void> cancelKhatma() async {
    _beforeLastWird = null;
    _scheduledReminder = null;
    await _reminderService.cancelReminder(_khatmaReminderNotificationId);
    _logFailure(await repository.deleteActiveKhatma());
    _logFailure(await repository.clearWirdPosition());
    _activeKhatma = null;
    _savedWirdPosition = null;
    notifyListeners();
  }

  /// Text and time of the reminder this provider last scheduled.
  String? _scheduledReminder;

  /// Reschedules the reminder when today's range or its time has changed
  /// since it was last scheduled. A plan with an end date moves its daily
  /// range with the calendar, so a reminder scheduled yesterday can name a
  /// range that is no longer today's. Call on startup and on resume.
  Future<void> refreshReminder() async {
    final KhatmaModel? khatma = _activeKhatma;
    if (khatma == null || khatma.isCompleted) return;
    if (_scheduledReminder == _reminderSignature(khatma)) return;
    await _scheduleKhatmaReminder(khatma);
  }

  String _reminderBody(KhatmaModel khatma) => appL10n.khatmaProviderMessage2(
    khatma.amountValue,
    khatma.todayFromUnit.toString(),
    khatma.todayToUnit.toString(),
  );

  String _reminderSignature(KhatmaModel khatma) =>
      '${khatma.id}|${khatma.reminderHour}:${khatma.reminderMinute}|'
      '${_reminderBody(khatma)}';

  /// A saved plan stays valid when its reminder cannot be scheduled.
  Future<void> _scheduleKhatmaReminder(KhatmaModel khatma) async {
    try {
      if (khatma.isCompleted) {
        _scheduledReminder = null;
        await _reminderService.cancelReminder(_khatmaReminderNotificationId);
        return;
      }

      await _reminderService.scheduleDailyReminder(
        notificationId: _khatmaReminderNotificationId,
        title: appL10n.khatmaProviderMessage1,
        body: _reminderBody(khatma),
        hour: khatma.reminderHour,
        minute: khatma.reminderMinute,
        payload: 'khatma',
        payloadData: <String, dynamic>{
          'feature': 'khatma',
          'khatmaId': khatma.id,
        },
      );
      _scheduledReminder = _reminderSignature(khatma);
    } catch (error) {
      developer.log(
        'Khatma reminder scheduling failed',
        name: 'sakina_app.khatma',
        level: 1000,
        error: error,
      );
    }
  }
}
