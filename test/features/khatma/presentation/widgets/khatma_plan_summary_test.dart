import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/features/khatma/domain/models/khatma_model.dart';
import 'package:sakina_app/features/khatma/presentation/widgets/khatma_plan_fields.dart';

void main() {
  Future<String> summary(
    WidgetTester tester, {
    required int days,
    required bool todayRead,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KhatmaPlanSummary(
            unit: KhatmaTrackingUnit.juz,
            units: 20,
            goalType: KhatmaGoalType.byDuration,
            durationDays: days,
            dailyTarget: 1,
            todayRead: todayRead,
          ),
        ),
      ),
    );
    return tester.widget<Text>(find.byType(Text)).data!;
  }

  String inDays(int days) {
    final now = DateTime.now();
    return const DefaultMaterialLocalizations().formatShortDate(
      DateTime(now.year, now.month, now.day + days),
    );
  }

  String latin(String text) => text.replaceAllMapped(
    RegExp('[٠-٩]'),
    (m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
  );

  testWidgets('the last day counts from today, or from tomorrow once the wird '
      'of the day is read', (tester) async {
    expect(
      latin(await summary(tester, days: 1, todayRead: false)),
      contains(inDays(0)),
    );
    expect(
      latin(await summary(tester, days: 1, todayRead: true)),
      contains(inDays(1)),
    );
    expect(
      latin(await summary(tester, days: 5, todayRead: true)),
      contains(inDays(5)),
    );
  });
}
