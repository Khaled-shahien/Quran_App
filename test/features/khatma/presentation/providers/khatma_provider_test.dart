import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:sakina_app/core/result/result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sakina_app/features/khatma/data/repositories/khatma_repository.dart';
import 'package:sakina_app/features/khatma/domain/models/khatma_model.dart';
import 'package:sakina_app/features/khatma/domain/services/khatma_reminder_service.dart';
import 'package:sakina_app/features/khatma/presentation/providers/khatma_provider.dart';

class FakeKhatmaReminderService implements KhatmaReminderService {
  int scheduleCount = 0;
  int cancelCount = 0;
  int? lastCancelId;
  int? lastScheduleId;

  @override
  Future<void> cancelReminder(int notificationId) async {
    cancelCount++;
    lastCancelId = notificationId;
  }

  @override
  Future<void> scheduleDailyReminder({
    required int notificationId,
    required String title,
    required String body,
    required int hour,
    required int minute,
    String? payload,
    Map<String, dynamic>? payloadData,
  }) async {
    scheduleCount++;
    lastScheduleId = notificationId;
  }
}

KhatmaModel _baseKhatma({double completedUnits = 0, bool isCompleted = false}) {
  return KhatmaModel(
    id: 'k1',
    startMode: 'بداية المصحف',
    startJuz: 1,
    startDate: DateTime(2026, 3, 1),
    trackingUnit: KhatmaTrackingUnit.juz,
    goalType: KhatmaGoalType.byDailyAmount,
    plannedDurationDays: 30,
    dailyTargetUnits: 1,
    completedUnits: completedUnits,
    reminderHour: 8,
    reminderMinute: 0,
    isCompleted: isCompleted,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('startNewKhatma schedules daily reminder', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repository = KhatmaRepositoryImpl(prefs: prefs);
    final reminders = FakeKhatmaReminderService();

    final provider = KhatmaProvider(
      repository: repository,
      reminderService: reminders,
    );

    await provider.startNewKhatma(_baseKhatma());

    expect(provider.hasActiveKhatma, isTrue);
    expect(reminders.scheduleCount, 1);
    expect(reminders.lastScheduleId, 1205);
  });

  test('markCurrentWirdAsFinished updates progress and logs', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repository = KhatmaRepositoryImpl(prefs: prefs);
    final reminders = FakeKhatmaReminderService();

    final provider = KhatmaProvider(
      repository: repository,
      reminderService: reminders,
    );

    await provider.startNewKhatma(_baseKhatma());
    await provider.markCurrentWirdAsFinished();

    final active = provider.activeKhatma;
    expect(active, isNotNull);
    expect(active!.completedUnits, 1);
    expect(active.dailyLogs.length, 1);
    expect(active.completedWirds.length, 1);
    expect(active.isCompleted, isFalse);
  });

  test(
    'saved wird position is cleared when current wird is finished',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repository = KhatmaRepositoryImpl(prefs: prefs);
      final reminders = FakeKhatmaReminderService();

      final provider = KhatmaProvider(
        repository: repository,
        reminderService: reminders,
      );

      await provider.startNewKhatma(_baseKhatma());
      final bool saved = await provider.saveWirdPosition(
        trackingUnitValue: 'juz',
        fromUnit: 1,
        toUnit: 1,
        surahNumber: 2,
        ayahNumber: 20,
        pageNumber: 4,
        pageIndex: 1,
      );

      expect(saved, isTrue);
      expect(provider.savedWirdPosition, isNotNull);
      expect(repository.getSavedWirdPosition().valueOrNull, isNotNull);

      await provider.markCurrentWirdAsFinished();

      expect(provider.savedWirdPosition, isNull);
      expect(repository.getSavedWirdPosition().valueOrNull, isNull);
    },
  );

  test('saved wird position ignores a different current range', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repository = KhatmaRepositoryImpl(prefs: prefs);
    final reminders = FakeKhatmaReminderService();

    final provider = KhatmaProvider(
      repository: repository,
      reminderService: reminders,
    );

    await provider.startNewKhatma(_baseKhatma());
    final bool saved = await provider.saveWirdPosition(
      trackingUnitValue: 'juz',
      fromUnit: 2,
      toUnit: 2,
      surahNumber: 2,
      ayahNumber: 142,
      pageNumber: 22,
      pageIndex: 0,
    );

    expect(saved, isFalse);
    expect(provider.savedWirdPosition, isNull);
    expect(repository.getSavedWirdPosition().valueOrNull, isNull);
  });

  test('markCurrentWirdAsFinished cancels reminder on completion', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repository = KhatmaRepositoryImpl(prefs: prefs);
    final reminders = FakeKhatmaReminderService();

    final provider = KhatmaProvider(
      repository: repository,
      reminderService: reminders,
    );

    await provider.startNewKhatma(_baseKhatma(completedUnits: 29));
    await provider.markCurrentWirdAsFinished();

    final active = provider.activeKhatma;
    expect(active, isNotNull);
    expect(active!.isCompleted, isTrue);
    expect(reminders.cancelCount, 1);
    expect(reminders.lastCancelId, 1205);
  });

  group('changing one\'s mind', () {
    late SharedPreferences prefs;
    late KhatmaRepositoryImpl repository;
    late KhatmaProvider provider;
    Future<void> open(KhatmaModel khatma) async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      repository = KhatmaRepositoryImpl(prefs: prefs);
      provider = KhatmaProvider(
        repository: repository,
        reminderService: FakeKhatmaReminderService(),
      );
      await provider.startNewKhatma(khatma);
    }

    test('a wird marked by mistake is taken back whole', () async {
      await open(_baseKhatma());
      final before = provider.activeKhatma!.toJson();
      await provider.saveWirdPosition(
        trackingUnitValue: 'juz',
        fromUnit: 1,
        toUnit: 1,
        surahNumber: 2,
        ayahNumber: 20,
        pageNumber: 4,
        pageIndex: 1,
      );
      await provider.markCurrentWirdAsFinished();
      expect(provider.activeKhatma!.todayFromUnit, 2);

      await provider.undoLastWird();
      expect(provider.activeKhatma!.toJson(), before);
      expect(repository.getActiveKhatma().valueOrNull!.toJson(), before);
      expect(provider.savedWirdPosition?.ayahNumber, 20);
      expect(repository.getSavedWirdPosition().valueOrNull?.ayahNumber, 20);

      // Only the last one, and only once.
      await provider.undoLastWird();
      expect(provider.activeKhatma!.toJson(), before);
    });

    test('a finished khatma is remembered, and forgotten by undo', () async {
      await open(_baseKhatma(completedUnits: 29));
      await provider.markCurrentWirdAsFinished();
      expect(provider.completedKhatmas.single.id, 'k1');
      expect(repository.getCompletedKhatmas().valueOrNull, hasLength(1));
      // Nothing is left to mark.
      final done = provider.activeKhatma;
      await provider.markCurrentWirdAsFinished();
      expect(provider.activeKhatma, same(done));

      await provider.undoLastWird();
      expect(provider.completedKhatmas, isEmpty);
      expect(repository.getCompletedKhatmas().valueOrNull, isEmpty);

      await provider.markCurrentWirdAsFinished();
      await provider.startNewKhatma(_baseKhatma().copyWith(id: 'k2'));
      expect(provider.completedKhatmas.single.id, 'k1');
      final reopened = KhatmaProvider(
        repository: repository,
        reminderService: FakeKhatmaReminderService(),
      );
      expect(reopened.completedKhatmas.single.id, 'k1');
      expect(reopened.activeKhatma!.id, 'k2');
    });

    test('a khatma finished in the released version joins the list', () async {
      final old =
          _baseKhatma(completedUnits: 30, isCompleted: true)
              .copyWith(
                completedWirds: [
                  KhatmaCompletedWird(
                    fromUnit: 30,
                    toUnit: 30,
                    completedAt: DateTime(2026, 3, 30),
                  ),
                ],
              )
              .toJson()
            ..remove('start_unit');
      SharedPreferences.setMockInitialValues({
        'active_khatma_plan': jsonEncode(old),
      });
      prefs = await SharedPreferences.getInstance();
      repository = KhatmaRepositoryImpl(prefs: prefs);
      provider = KhatmaProvider(
        repository: repository,
        reminderService: FakeKhatmaReminderService(),
      );
      expect(provider.completedKhatmas.single.days, 30);
      await pumpEventQueue();
      expect(repository.getCompletedKhatmas().valueOrNull, hasLength(1));
    });

    test('the pace changes without losing what was read', () async {
      await open(_baseKhatma(completedUnits: 10));
      const evening = TimeOfDay(hour: 21, minute: 30);
      await provider.updatePlan(daysLeft: 5, reminder: evening);
      var plan = provider.activeKhatma!;
      expect(plan.completedUnits, 10);
      expect(plan.startDate, DateTime(2026, 3, 1));
      expect((plan.todayFromUnit, plan.todayToUnit), (11, 14));
      expect(plan.daysLeft, 5);
      expect((plan.reminderHour, plan.reminderMinute), (21, 30));

      await provider.updatePlan(dailyTargetUnits: 2, reminder: evening);
      plan = repository.getActiveKhatma().valueOrNull!;
      expect(plan.goalType, KhatmaGoalType.byDailyAmount);
      expect((plan.todayFromUnit, plan.todayToUnit), (11, 12));
    });

    // The days of the old plan used to be taken from those of the new one.
    test('and the wirds left follow the new pace', () async {
      await open(_baseKhatma(completedUnits: 10));
      expect(provider.activeKhatma!.wirdsLeft, 20);
      const morning = TimeOfDay(hour: 8, minute: 0);
      await provider.updatePlan(dailyTargetUnits: 3, reminder: morning);
      expect(provider.activeKhatma!.wirdsLeft, 7);
      await provider.updatePlan(daysLeft: 5, reminder: morning);
      expect(provider.activeKhatma!.wirdsLeft, 5);
    });

    test('a pace chosen after the wird of the day starts tomorrow', () async {
      await open(_baseKhatma(completedUnits: 10));
      const morning = TimeOfDay(hour: 8, minute: 0);
      await provider.markCurrentWirdAsFinished();
      final read = provider.activeKhatma!;
      expect(read.isTodayRead, isTrue);
      await provider.updatePlan(daysLeft: 5, reminder: morning);
      final plan = provider.activeKhatma!;
      expect(plan.wirdsLeft, 5);
      expect(plan.daysToCome, 5);
      expect(
        plan.todayUnits,
        (read.remainingUnits / 5).ceil(),
        reason: 'what the plan sheet promised a day',
      );
    });

    test('an unreadable list of finished khatmas is kept aside', () async {
      SharedPreferences.setMockInitialValues({'completed_khatmas': '[{"id'});
      prefs = await SharedPreferences.getInstance();
      repository = KhatmaRepositoryImpl(prefs: prefs);
      expect(repository.getCompletedKhatmas(), isA<Err<Object?>>());
      await repository.saveCompletedKhatmas(const []);
      expect(prefs.getString('completed_khatmas'), '[]');
      expect(prefs.getString('completed_khatmas_unreadable'), '[{"id');
    });
  });

  khatmaRepositoryResultTests();
}

void khatmaRepositoryResultTests() {
  test('corrupt stored plan is a StorageFailure, not a crash', () async {
    SharedPreferences.setMockInitialValues({'active_khatma_plan': '{oops'});
    final repo = KhatmaRepositoryImpl(
      prefs: await SharedPreferences.getInstance(),
    );
    expect(repo.getActiveKhatma().failureOrNull, isA<StorageFailure>());
    expect(repo.getSavedWirdPosition().valueOrNull, isNull);
  });
}
