import 'package:flutter/foundation.dart';

import '../../../../core/result/result.dart';
import '../../domain/entities/sira_entities.dart';
import '../../domain/repositories/sira_repository.dart';
import '../../domain/services/sira_search.dart';

/// App-scoped holder of the catalog. Created lazily by the provider tree,
/// so nothing is read until the section is first opened.
class SiraController extends ChangeNotifier {
  SiraController({required SiraRepository repository})
    : _repository = repository;

  final SiraRepository _repository;

  SiraCatalog? _catalog;
  SiraSearchIndex? _index;
  bool _loading = false;
  bool _failed = false;
  bool _disposed = false;

  SiraCatalog? get catalog => _catalog;
  bool get isLoading => _loading;
  bool get hasError => _failed;

  /// Built on the first search, then kept.
  SiraSearchIndex? get searchIndex {
    final SiraCatalog? catalog = _catalog;
    if (catalog == null) return null;
    return _index ??= SiraSearchIndex(catalog);
  }

  /// Loads the catalog unless it is loaded or loading. Safe to call from
  /// every screen's initState.
  Future<void> ensureLoaded() async {
    if (_catalog != null || _loading) return;
    _loading = true;
    _failed = false;
    _notify();
    switch (await _repository.getCatalog()) {
      case Success(:final value):
        _catalog = value;
      case Err(:final failure):
        _failed = true;
        debugPrint('Sira catalog failed to load: ${failure.cause}');
    }
    _loading = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
