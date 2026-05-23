import 'package:flutter/widgets.dart';

// SDK-5: ProductPilotGoRouterObserver per LLD §6.6
//
// A NavigatorObserver intended to be passed into a GoRouter via the
// `observers:` slot. We deliberately avoid hard-typing against `GoRouter`
// state (which has shifted across major versions) and instead rely on the
// established `Route.settings.name` contract that go_router populates from
// the route's `name` / `path` field.
class ProductPilotGoRouterObserver extends NavigatorObserver {
  ProductPilotGoRouterObserver({required this.onScreenView});

  /// Called with (newScreenName, previousScreenName).
  final void Function(String screenName, String? previousScreen) onScreenView;

  String? _previousScreenName;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    final name = _extractName(route);
    if (name != null) {
      onScreenView(name, _previousScreenName);
      _previousScreenName = name;
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    final name = newRoute != null ? _extractName(newRoute) : null;
    if (name != null) {
      onScreenView(name, _previousScreenName);
      _previousScreenName = name;
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    // After pop, the active route is `previousRoute`. Re-emit as a screen
    // view so analytics see the "return" navigation.
    if (previousRoute == null) return;
    final name = _extractName(previousRoute);
    if (name != null) {
      onScreenView(name, _previousScreenName);
      _previousScreenName = name;
    }
  }

  /// Returns the best-effort screen name. We prefer `Page.name` when
  /// the route's settings are a [Page]; otherwise fall back to the standard
  /// `RouteSettings.name`.
  String? _extractName(Route<dynamic> route) {
    final settings = route.settings;
    if (settings is Page) {
      final name = settings.name;
      if (name != null && name.isNotEmpty) return name;
    }
    final fallback = settings.name;
    if (fallback != null && fallback.isNotEmpty) return fallback;
    return null;
  }
}
