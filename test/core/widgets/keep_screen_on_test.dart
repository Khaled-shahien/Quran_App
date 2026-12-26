import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/core/widgets/keep_screen_on.dart';

void main() {
  late List<Object?> calls;

  setUp(() {
    calls = [];
    const channel = MethodChannel('sakina/screen');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.arguments);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  });

  Widget page({required bool enabled}) => KeepScreenOn(
    enabled: enabled,
    child: const ColoredBox(color: Color(0xFF000000)),
  );

  testWidgets('holds the screen while shown and lets go when left', (
    tester,
  ) async {
    await tester.pumpWidget(page(enabled: true));
    expect(calls, [true]);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(calls, [true, false]);
  });

  testWidgets('lets go ten minutes after the last touch', (tester) async {
    await tester.pumpWidget(page(enabled: true));
    await tester.pump(const Duration(minutes: 9));
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(minutes: 9));
    expect(calls, [true]);
    await tester.pump(const Duration(minutes: 1));
    expect(calls, [true, false]);
    // Picked up again.
    await tester.tapAt(const Offset(10, 10));
    expect(calls, [true, false, true]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('does nothing when switched off', (tester) async {
    await tester.pumpWidget(page(enabled: false));
    await tester.tapAt(const Offset(10, 10));
    expect(calls, isEmpty);
    await tester.pumpWidget(page(enabled: true));
    await tester.pumpWidget(page(enabled: false));
    expect(calls, [true, false]);
  });

  // Going on to the next surah opens the new reader before the finished one
  // is gone; its goodbye used to turn the hold off for both.
  testWidgets('a reader that leaves does not let go for the one that came', (
    tester,
  ) async {
    Widget readers(List<String> names) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          for (final name in names)
            KeyedSubtree(key: ValueKey(name), child: page(enabled: true)),
        ],
      ),
    );
    await tester.pumpWidget(readers(['finished']));
    await tester.pumpWidget(readers(['finished', 'next']));
    await tester.pumpWidget(readers(['next']));
    expect(calls, [true]);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(calls, [true, false]);
  });
}
