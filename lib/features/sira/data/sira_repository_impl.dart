import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/result/result.dart';
import '../domain/entities/sira_entities.dart';
import '../domain/repositories/sira_repository.dart';
import 'sira_catalog_parser.dart';

typedef SiraAssetLoader = Future<String> Function(String path);
typedef SiraParseRunner =
    Future<SiraCatalog> Function(
      SiraCatalog Function(String) parse,
      String raw,
    );

/// Reads the catalog from the app bundle. Offline: no network is involved.
class SiraRepositoryImpl implements SiraRepository {
  SiraRepositoryImpl({SiraAssetLoader? loadAsset, SiraParseRunner? runParse})
    : _loadAsset = loadAsset ?? rootBundle.loadString,
      _runParse = runParse ?? _inIsolate;

  static const String assetPath = 'assets/sira/sira_catalog.json';

  final SiraAssetLoader _loadAsset;
  final SiraParseRunner _runParse;
  Future<SiraCatalog>? _loading;

  // Parsing ~400 KB of JSON stays off the UI thread.
  static Future<SiraCatalog> _inIsolate(
    SiraCatalog Function(String) parse,
    String raw,
  ) => compute(parse, raw);

  @override
  Future<Result<SiraCatalog>> getCatalog() => Result.guard(
    () => _loading ??= _read().catchError((Object error) {
      // A failed read is not cached, so the user can retry.
      _loading = null;
      throw error;
    }),
    onError: (error, _) => ContentFailure(cause: error),
  );

  Future<SiraCatalog> _read() async =>
      _runParse(parseSiraCatalog, await _loadAsset(assetPath));
}
