import 'package:flutter/widgets.dart';

import '../../product_pilot.dart';

// SDK-008: NavigatorObserver per LLD §6.7
//
// Hooks into the Navigator stack to emit `screen_view` events whenever the
// active route changes. The actual `screen_duration` calculation is done by
// `ScreenTracker` inside the client.
class ProductPilotNavigatorObserver extends NavigatorObserver {
  ProductPilotNavigatorObserver();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _trackScreen(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _trackScreen(newRoute, oldRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    // After pop, the active route is `previousRoute`.
    _trackScreen(previousRoute, route);
  }

  void _trackScreen(Route<dynamic>? current, Route<dynamic>? previous) {
    if (current == null) return;
    final screenName =
        current.settings.name ?? current.runtimeType.toString();
    // Fire-and-forget; never block the framework.
    // ignore: discarded_futures
    ProductPilot.trackScreen(screenName);
  }
}
