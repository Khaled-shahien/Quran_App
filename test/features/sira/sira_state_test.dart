import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/core/result/result.dart';
import 'package:sakina_app/core/services/user_data_backup.dart';
import 'package:sakina_app/features/sira/data/sira_catalog_parser.dart';
import 'package:sakina_app/features/sira/data/sira_repository_impl.dart';
import 'package:sakina_app/features/sira/domain/entities/sira_entities.dart';
import 'package:sakina_app/features/sira/domain/entities/sira_item.dart';
import 'package:sakina_app/features/sira/presentation/providers/sira_controller.dart';
import 'package:sakina_app/features/sira/presentation/providers/sira_favorites_controller.dart';
import 'package:sakina_app/features/sira/presentation/providers/sira_progress_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:io';

import 'sira_test_helpers.dart';

Future<SiraCatalog> _inline(SiraCatalog Function(String) parse, String raw) =>
    Future<SiraCatalog>.value(parse(raw));

void main() {
  group('SiraItemKey', () {
    test('round-trips its stored form and knows its route', () {
      const SiraItemKey badr = SiraItemKey.battle('badr');
      expect(badr.storageKey, 'battle:badr');
      expect(SiraItemKey.tryParse('battle:badr'), badr);
      expect(badr.location, '/sira/battles/badr');
      expect(
        const SiraItemKey.companion('aisha').location,
        '/sira/companions/aisha',
      );
      for (final String bad in <String>['', 'badr', 'battle:', ':x', 'x:y']) {
        expect(SiraItemKey.tryParse(bad), isNull, reason: bad);
      }
    });
  });

  group('SiraRepositoryImpl', () {
    test('reads and parses the asset once', () async {
      int reads = 0;
      final SiraRepositoryImpl repository = SiraRepositoryImpl(
        loadAsset: (path) async {
          reads++;
          expect(path, SiraRepositoryImpl.assetPath);
          return File(siraAssetPath).readAsString();
        },
        runParse: _inline,
      );
      final Result<SiraCatalog> first = await repository.getCatalog();
      final Result<SiraCatalog> second = await repository.getCatalog();
      expect(first.valueOrNull!.battles, isNotEmpty);
      expect(identical(first.valueOrNull, second.valueOrNull), isTrue);
      expect(reads, 1);
    });

    test('a failed read is reported and retried on the next call', () async {
      bool fail = true;
      final SiraRepositoryImpl repository = SiraRepositoryImpl(
        loadAsset: (_) async {
          if (fail) throw StateError('missing');
          return File(siraAssetPath).readAsString();
        },
        runParse: _inline,
      );
      expect(await repository.getCatalog(), isA<Err<SiraCatalog>>());
      fail = false;
      expect(await repository.getCatalog(), isA<Success<SiraCatalog>>());
    });

    test('a malformed asset is a content failure', () async {
      final SiraRepositoryImpl repository = SiraRepositoryImpl(
        loadAsset: (_) async => '{"schemaVersion": 1}',
        runParse: (parse, raw) async => parseSiraCatalog(raw),
      );
      final Result<SiraCatalog> result = await repository.getCatalog();
      expect(result, isA<Err<SiraCatalog>>());
    });
  });

  group('SiraController', () {
    test('loads once and reports failures so the screen can retry', () async {
      final FakeSiraRepository repository = FakeSiraRepository(fail: true);
      final SiraController controller = SiraController(repository: repository);
      await controller.ensureLoaded();
      expect(controller.hasError, isTrue);
      expect(controller.catalog, isNull);

      repository.fail = false;
      await controller.ensureLoaded();
      await controller.ensureLoaded();
      expect(controller.hasError, isFalse);
      expect(controller.catalog, isNotNull);
      expect(controller.searchIndex, same(controller.searchIndex));
      expect(repository.calls, 2);
    });
  });

  group('SiraFavoritesController', () {
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
    });

    test('toggles, keeps newest first and survives a restart', () async {
      final SiraFavoritesController favorites = SiraFavoritesController(prefs);
      expect(await favorites.toggle(const SiraItemKey.battle('badr')), isTrue);
      expect(
        await favorites.toggle(const SiraItemKey.companion('aisha')),
        isTrue,
      );
      expect(favorites.items.first, const SiraItemKey.companion('aisha'));

      final SiraFavoritesController reopened = SiraFavoritesController(prefs);
      expect(reopened.items, favorites.items);

      expect(await favorites.toggle(const SiraItemKey.battle('badr')), isFalse);
      await favorites.remove(const SiraItemKey.companion('aisha'));
      expect(SiraFavoritesController(prefs).items, isEmpty);
    });

    test('reads damaged data without failing', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        SiraFavoritesController.key:
            '["battle:badr", 5, "nonsense", "battle:badr", "companion:ali"]',
      });
      final SharedPreferences damaged = await SharedPreferences.getInstance();
      expect(SiraFavoritesController(damaged).items, const <SiraItemKey>[
        SiraItemKey.battle('badr'),
        SiraItemKey.companion('ali'),
      ]);
      SharedPreferences.setMockInitialValues(<String, Object>{
        SiraFavoritesController.key: '{not json',
      });
      final SharedPreferences broken = await SharedPreferences.getInstance();
      expect(SiraFavoritesController(broken).items, isEmpty);
    });
  });

  group('SiraProgressController', () {
    test('counts pages read per kind and keeps them', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final SiraProgressController progress = SiraProgressController(prefs);
      int notified = 0;
      progress.addListener(() => notified++);
      await progress.markRead(const SiraItemKey.battle('badr'));
      await progress.markRead(const SiraItemKey.battle('badr'));
      await progress.markRead(const SiraItemKey.companion('umar'));
      expect(notified, 2);
      expect(progress.readCount(SiraKind.battle), 1);
      expect(progress.readCount(SiraKind.companion), 1);
      expect(
        SiraProgressController(
          prefs,
        ).isRead(const SiraItemKey.companion('umar')),
        isTrue,
      );
    });
  });

  test('backups carry saved items and pages read', () {
    expect(UserDataBackup.keys, contains(SiraFavoritesController.key));
    expect(UserDataBackup.keys, contains(SiraProgressController.key));
  });
}
