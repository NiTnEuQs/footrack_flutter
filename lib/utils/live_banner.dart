import "package:flutter/widgets.dart";

/// Route name of the live match screen. The banner hides only while this
/// route is the top page. A dialog on top of it does not count.
const matchScreenRouteName = "/match";

/// Keeps the last underway matches when [incoming] is empty.
///
/// The season match list starts empty and is replaced by a Firestore
/// snapshots listener. An empty emission is not proof that the match ended.
/// A non-empty list is trusted: if none of those matches are underway, the
/// banner goes away.
List<T> stickyUnderway<T>({
  required bool seasonChanged,
  required List<T> incoming,
  required List<T> previous,
  required bool Function(T match) underway,
}) {
  if (seasonChanged) {
    return [
      for (final match in incoming)
        if (underway(match)) match,
    ];
  }
  if (incoming.isEmpty) return previous;
  return [
    for (final match in incoming)
      if (underway(match)) match,
  ];
}

/// True when the top non-popup route is the match screen.
bool matchRouteIsOnTop(Iterable<({String? name, bool popup})> stack) {
  final routes = stack.toList();
  for (var index = routes.length - 1; index >= 0; index--) {
    final route = routes[index];
    if (route.popup) continue;
    return route.name == matchScreenRouteName;
  }
  return false;
}

/// Tracks whether the match screen is the visible page route.
class MatchRouteObserver extends NavigatorObserver {
  final ValueNotifier<bool> onMatch = ValueNotifier(false);
  final List<Route<dynamic>> _stack = [];

  void _publish() {
    final next = matchRouteIsOnTop([
      for (final route in _stack)
        (name: route.settings.name, popup: route is PopupRoute<dynamic>),
    ]);
    if (onMatch.value != next) onMatch.value = next;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
    _publish();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _publish();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _publish();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) {
      final index = _stack.indexOf(oldRoute);
      if (newRoute != null && index >= 0) {
        _stack[index] = newRoute;
      } else {
        _stack.remove(oldRoute);
        if (newRoute != null) _stack.add(newRoute);
      }
    } else if (newRoute != null) {
      _stack.add(newRoute);
    }
    _publish();
  }
}

final matchRouteObserver = MatchRouteObserver();
