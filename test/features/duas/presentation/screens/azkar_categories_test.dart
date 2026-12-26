import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sakina_app/features/duas/domain/azkar_category.dart';
import 'package:sakina_app/features/duas/presentation/azkar_categories.dart';
import 'package:sakina_app/features/duas/presentation/screens/azkar_screen.dart';
import 'package:sakina_app/l10n/app_localizations.dart';

/// The interface language must not decide which adhkar a card opens.
void main() {
  final content = {
    for (final category
        in (jsonDecode(File('assets/prayers_data.json').readAsStringSync())
                as List)
            .cast<Map<String, dynamic>>())
      category['category'] as String,
  };

  test('every category is one the content has, and none is left out', () {
    expect({for (final c in AzkarCategory.values) c.key}, content);
  });

  testWidgets('in English every card opens its own adhkar', (tester) async {
    tester.view
      ..physicalSize = const Size(800, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final opened = <String>[];
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const AzkarScreen()),
        GoRoute(
          path: '/azkar/details',
          builder: (_, state) {
            opened.add((state.extra! as Map)['categoryName'] as String);
            return const Scaffold();
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(tester.element(find.byType(AzkarScreen)))!;
    for (final category in AzkarCategory.values) {
      expect(category.title(l10n), isNot(category.key));
      opened.clear();
      await tester.tap(find.text(category.title(l10n)).last);
      await tester.pumpAndSettle();
      expect(opened.toSet(), {category.key});
      router.pop();
      await tester.pumpAndSettle();
    }
  });
}
