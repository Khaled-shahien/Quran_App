import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/sira_item.dart';

/// Which battles and companions the reader has read to the end, kept on
/// the device under [key] (carried by backups).
class SiraProgressController extends ChangeNotifier {
  SiraProgressController(this._prefs) : _read = _load(_prefs);

  static const String key = 'sira_read_v1';

  final SharedPreferences _prefs;
  Set<SiraItemKey> _read;

  bool isRead(SiraItemKey item) => _read.contains(item);

  /// How many items of [kind] have been read.
  int readCount(SiraKind kind) => _read.where((i) => i.kind == kind).length;

  /// Records [item] as read. Does nothing if it already is.
  Future<void> markRead(SiraItemKey item) async {
    if (_read.contains(item)) return;
    _read = <SiraItemKey>{..._read, item};
    notifyListeners();
    await _prefs.setString(
      key,
      jsonEncode(<String>[for (final SiraItemKey i in _read) i.storageKey]),
    );
  }

  static Set<SiraItemKey> _load(SharedPreferences prefs) {
    final String? raw = prefs.getString(key);
    if (raw == null) return <SiraItemKey>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return <SiraItemKey>{};
      return <SiraItemKey>{
        for (final Object? value in decoded)
          if (value is String) ?SiraItemKey.tryParse(value),
      };
    } on FormatException {
      return <SiraItemKey>{};
    }
  }
}
