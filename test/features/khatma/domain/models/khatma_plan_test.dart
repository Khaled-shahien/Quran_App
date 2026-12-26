import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/features/khatma/domain/models/completed_khatma.dart';
import 'package:sakina_app/features/khatma/domain/models/khatma_model.dart';
import 'package:sakina_app/features/khatma/domain/models/wird_reading_position.dart';
import 'package:sakina_app/features/quran/domain/services/quran_divisions.dart';

KhatmaModel _plan({
  KhatmaTrackingUnit unit = KhatmaTrackingUnit.page,
  KhatmaGoalType goal = KhatmaGoalType.byDuration,
  int startJuz = 1,
  int? startUnit,
  int days = 30,
  double daily = 20,
  double completed = 0,
  int startedDaysAgo = 0,
  List<KhatmaCompletedWird> wirds = const [],
}) {
  final now = DateTime.now();
  return KhatmaModel(
    id: 'k',
    startMode: 'بداية المصحف',
    startJuz: startJuz,
    startUnit: startUnit,
    startDate: DateTime(now.year, now.month, now.day - startedDaysAgo, 23, 50),
    trackingUnit: unit,
    goalType: goal,
    plannedDurationDays: days,
    dailyTargetUnits: daily,
    completedUnits: completed,
    completedWirds: wirds,
    reminderHour: 8,
    reminderMinute: 0,
  );
}

void main() {
  test('the juz pages are those of the mushaf the app shows', () {
    final surahs =
        (jsonDecode(File('assets/quran_master.json').readAsStringSync())
                as List)
            .cast<Map<String, dynamic>>();
    final divisions = QuranDivisions.fromSurahs(surahs);
    expect(juzStartPages, [for (final juz in divisions.juz) juz.page]);
    expect(juzOfPage(1), 1);
    expect(juzOfPage(21), 1);
    expect(juzOfPage(22), 2);
    expect(juzOfPage(121), 7);
    expect(juzOfPage(604), 30);
  });

  test('a page plan starts on the first page of its juz', () {
    expect(KhatmaTrackingUnit.page.firstUnitOfJuz(1), 1);
    expect(KhatmaTrackingUnit.page.firstUnitOfJuz(2), 22);
    expect(KhatmaTrackingUnit.page.firstUnitOfJuz(30), 582);
    expect(KhatmaTrackingUnit.hizb.firstUnitOfJuz(30), 59);
    final plan = _plan(startJuz: 30, startUnit: 582);
    expect(plan.todayFromUnit, 582);
    expect(plan.plannedUnits, 23);
    expect(plan.currentJuz, 30);
  });

  test('a plan saved by the released version keeps its pages', () {
    // As 1.0.0 wrote it: no start_unit, counted from page 21 for juz 2.
    final saved = _plan(startJuz: 2, completed: 40).toJson()
      ..remove('start_unit');
    final opened = KhatmaModel.fromJson(
      jsonDecode(jsonEncode(saved)) as Map<String, dynamic>,
    );
    expect(opened.startUnit, isNull);
    expect(opened.todayFromUnit, 61);
    expect(opened.plannedUnits, 584);
    // And keeps them when saved again by this version.
    final again = KhatmaModel.fromJson(
      jsonDecode(jsonEncode(opened.toJson())) as Map<String, dynamic>,
    );
    expect(again.todayFromUnit, 61);
  });

  test('days are counted by the calendar, not by 24 hours', () {
    // Started ten minutes before midnight: today is the second day.
    expect(_plan(startedDaysAgo: 1).daysSinceStart, 1);
    expect(_plan(startedDaysAgo: 1).daysLeft, 29);
    // Every start of the past year, so that clock changes are crossed.
    for (var ago = 0; ago < 366; ago++) {
      expect(_plan(startedDaysAgo: ago).daysSinceStart, ago);
    }
    expect(_plan(startedDaysAgo: 45).daysLeft, 1);
  });

  test('the promised number of days is what following the wird takes', () {
    int follow(KhatmaModel plan) {
      // Reads each day what the plan asks for, as the app counts it.
      var left = plan.plannedUnits;
      var day = 0;
      while (left > 0) {
        final perDay = plan.goalType == KhatmaGoalType.byDuration
            ? left / (plan.plannedDurationDays - day).clamp(1, 9999)
            : plan.dailyTargetUnits;
        left -= perDay.ceil();
        day++;
      }
      return day;
    }

    for (final unit in KhatmaTrackingUnit.values) {
      for (final days in [1, 7, 29, 30, 40, 100, 700]) {
        final plan = _plan(unit: unit, days: days);
        expect(
          KhatmaModel.daysToFinish(
            units: plan.plannedUnits,
            goalType: KhatmaGoalType.byDuration,
            durationDays: days,
            dailyTarget: 1,
          ),
          follow(plan),
          reason: '$unit in $days days',
        );
      }
      for (final daily in [1.0, 2.0, 3.0, 7.0, 20.0]) {
        final plan = _plan(
          unit: unit,
          goal: KhatmaGoalType.byDailyAmount,
          daily: daily,
        );
        expect(
          KhatmaModel.daysToFinish(
            units: plan.plannedUnits,
            goalType: KhatmaGoalType.byDailyAmount,
            durationDays: 30,
            dailyTarget: daily,
          ),
          follow(plan),
          reason: '$daily $unit a day',
        );
      }
    }
  });

  test('the wirds ahead cover what is left, once and in order', () {
    for (final plan in [
      _plan(),
      _plan(completed: 41, startedDaysAgo: 3),
      _plan(days: 700),
      _plan(unit: KhatmaTrackingUnit.juz, startJuz: 12, days: 7),
      _plan(goal: KhatmaGoalType.byDailyAmount, daily: 7, completed: 600),
      _plan(startedDaysAgo: 90, completed: 100),
    ]) {
      final ahead = plan.wirdsAhead;
      expect(ahead, hasLength(plan.wirdsLeft));
      expect(ahead.first, (
        fromUnit: plan.todayFromUnit,
        toUnit: plan.todayToUnit,
      ));
      expect(ahead.last.toUnit, plan.totalUnits);
      for (var i = 1; i < ahead.length; i++) {
        expect(ahead[i].fromUnit, ahead[i - 1].toUnit + 1);
        expect(ahead[i].toUnit, greaterThanOrEqualTo(ahead[i].fromUnit));
      }
    }
    expect(_plan(completed: 604).wirdsAhead, isEmpty);
  });

  test('once today is read the wirds ahead start tomorrow', () {
    final now = DateTime.now();
    KhatmaCompletedWird read(DateTime at) =>
        KhatmaCompletedWird(fromUnit: 1, toUnit: 21, completedAt: at);
    final today = _plan(completed: 21, wirds: [read(now)]);
    expect(today.isTodayRead, isTrue);
    // 583 pages in the 29 days after today, as tomorrow's card will ask.
    expect(today.wirdsAhead, hasLength(29));
    expect(today.wirdsAhead.first, (fromUnit: 22, toUnit: 42));
    expect(today.wirdsAhead.last.toUnit, 604);
    // And the card and the reminder already say the same.
    expect((today.todayFromUnit, today.todayToUnit), (22, 42));
    expect(today.daysToCome, 29);
    // On the last day of the plan there is still a day to come.
    expect(
      _plan(completed: 600, startedDaysAgo: 29, wirds: [read(now)]).daysToCome,
      1,
    );

    final yesterday = _plan(
      completed: 21,
      startedDaysAgo: 1,
      wirds: [read(DateTime(now.year, now.month, now.day - 1, 22))],
    );
    expect(yesterday.isTodayRead, isFalse);
    expect(yesterday.wirdsAhead, today.wirdsAhead);
    expect(yesterday.todayToUnit, 42);
  });

  test('a place saved in the wird is still there the next day', () {
    WirdReadingPosition placeIn(KhatmaModel plan) => WirdReadingPosition(
      khatmaId: plan.id,
      trackingUnit: plan.trackingUnit,
      fromUnit: plan.todayFromUnit,
      toUnit: plan.todayToUnit,
      surahNumber: 2,
      ayahNumber: 60,
      pageNumber: 9,
      pageIndex: 8,
      savedAt: DateTime.now(),
    );
    final place = placeIn(_plan());
    // Nothing was marked as read, so the plan asks for more each day.
    final later = _plan(startedDaysAgo: 5);
    expect(later.todayToUnit, greaterThan(place.toUnit));
    expect(place.matchesCurrentWird(later), isTrue);
    // The next wird has a place of its own.
    expect(place.matchesCurrentWird(_plan(completed: 21)), isFalse);
  });

  test('one damaged finished khatma does not hide the others', () {
    expect(CompletedKhatma.tryParse({'id': 'a'}), isNull);
    expect(CompletedKhatma.tryParse('x'), isNull);
    final khatma = CompletedKhatma.tryParse({
      'id': 'a',
      'start_juz': 1,
      'started_on': '2026-04-20T23:00:00.000',
      'finished_on': '2026-04-29T01:00:00.000',
    })!;
    expect(khatma.days, 10);
  });
}
