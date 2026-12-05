import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/sira_item.dart';

/// Saved battles and companions, newest first, kept on the device.
///
/// Stored as a JSON list of `battle:<id>` / `companion:<id>` under [key]
/// (carried by backups). Unreadable entries are dropped on read; ids that no
/// longer exist in the catalog are skipped by the screens.
class SiraFavoritesController extends ChangeNotifier {
  SiraFavoritesController(this._prefs) : _items = _read(_prefs);

  static const String key = 'sira_favorites_v1';

  final SharedPreferences _prefs;
  List<SiraItemKey> _items;

  List<SiraItemKey> get items => List<SiraItemKey>.unmodifiable(_items);

  bool contains(SiraItemKey item) => _items.contains(item);

  /// Saves [item] if it is not saved, otherwise removes it. Returns whether
  /// it is saved afterwards.
  Future<bool> toggle(SiraItemKey item) async {
    final bool saved = !_items.contains(item);
    _items = saved
        ? <SiraItemKey>[item, ..._items]
        : (<SiraItemKey>[..._items]..remove(item));
    notifyListeners();
    await _write();
    return saved;
  }

  Future<void> remove(SiraItemKey item) async {
    if (!_items.contains(item)) return;
    _items = <SiraItemKey>[..._items]..remove(item);
    notifyListeners();
    await _write();
  }

  Future<void> _write() => _prefs.setString(
    key,
    jsonEncode(<String>[for (final SiraItemKey i in _items) i.storageKey]),
  );

  static List<SiraItemKey> _read(SharedPreferences prefs) {
    final String? raw = prefs.getString(key);
    if (raw == null) return <SiraItemKey>[];
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return <SiraItemKey>[];
      final List<SiraItemKey> out = <SiraItemKey>[];
      for (final Object? value in decoded) {
        final SiraItemKey? item = value is String
            ? SiraItemKey.tryParse(value)
            : null;
        if (item != null && !out.contains(item)) out.add(item);
      }
      return out;
    } on FormatException {
      return <SiraItemKey>[];
    }
  }
}
