import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/core/navigation/page_in_front.dart';

void main() {
  testWidgets('a page is behind when anything opens above its navigator', (
    tester,
  ) async {
    final outer = GlobalKey<NavigatorState>();
    final inner = GlobalKey<NavigatorState>();
    late BuildContext tab;
    MaterialPageRoute<void> page(WidgetBuilder builder) =>
        MaterialPageRoute<void>(builder: builder);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: outer,
        home: Navigator(
          key: inner,
          onGenerateRoute: (_) => page((context) {
            tab = context;
            return const Text('prayers');
          }),
        ),
      ),
    );
    final route = ModalRoute.of(tab);
    expect(isPageInFront(route), isTrue);

    outer.currentState!.push(page((_) => const Text('month')));
    await tester.pumpAndSettle();
    expect(route!.isCurrent, isTrue, reason: 'its own navigator cannot tell');
    expect(isPageInFront(route), isFalse);

    outer.currentState!.pop();
    await tester.pumpAndSettle();
    expect(isPageInFront(route), isTrue);

    inner.currentState!.pushReplacement(page((_) => const Text('home')));
    await tester.pumpAndSettle();
    expect(isPageInFront(route), isFalse, reason: 'gone');
  });
}
