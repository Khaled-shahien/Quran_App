import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keeps the screen from turning off while [child] is shown and [enabled].
///
/// Reading a page takes longer than most screen timeouts. A phone put down
/// with the page open still goes dark: the screen is released [idle] after
/// the last touch, and held again on the next one. Android only; elsewhere
/// the system's own timeout applies.
class KeepScreenOn extends StatefulWidget {
  const KeepScreenOn({
    super.key,
    required this.enabled,
    required this.child,
    this.idle = const Duration(minutes: 10),
  });

  final bool enabled;
  final Duration idle;
  final Widget child;

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  State<KeepScreenOn> createState() => _KeepScreenOnState();
}

class _KeepScreenOnState extends State<KeepScreenOn> {
  static const MethodChannel _channel = MethodChannel('sakina/screen');

  /// Everyone who wants the screen on. The phone has a single switch, and
  /// for a moment two readers exist: the next surah opens before the
  /// finished one is gone.
  static final Set<_KeepScreenOnState> _holders = {};

  Timer? _idle;

  @override
  void initState() {
    super.initState();
    _touch();
  }

  @override
  void didUpdateWidget(KeepScreenOn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) _touch();
  }

  @override
  void dispose() {
    _idle?.cancel();
    _hold(false);
    super.dispose();
  }

  void _touch() {
    _idle?.cancel();
    if (widget.enabled && KeepScreenOn.isSupported) {
      _hold(true);
      _idle = Timer(widget.idle, () => _hold(false));
    } else {
      _hold(false);
    }
  }

  void _hold(bool on) {
    final bool before = _holders.isNotEmpty;
    on ? _holders.add(this) : _holders.remove(this);
    if (_holders.isNotEmpty == before) return;
    // Not worth an error to the reader: the page works either way.
    unawaited(
      _channel.invokeMethod<void>('keepOn', on).catchError((Object _) {}),
    );
  }

  @override
  Widget build(BuildContext context) =>
      Listener(onPointerDown: (_) => _touch(), child: widget.child);
}
