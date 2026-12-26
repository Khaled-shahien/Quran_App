import 'package:flutter/widgets.dart';

/// Whether [page] is what the user sees now.
///
/// [ModalRoute.isCurrent] alone only knows its own navigator. The tabs live in
/// an inner one, and many pages (the month table, a surah) open above it.
bool isPageInFront(ModalRoute<Object?>? page) {
  ModalRoute<Object?>? route = page;
  while (route != null) {
    final BuildContext? navigator = route.navigator?.context;
    if (!route.isCurrent || navigator == null) return false;
    route = ModalRoute.of(navigator);
  }
  return true;
}
