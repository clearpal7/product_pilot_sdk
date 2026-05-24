import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:product_pilot_sdk/src/observer/product_pilot_go_router_observer.dart';

// SDK-5 (LLD §6.6):
// ProductPilotGoRouterObserver records screen views as go_router navigates,
// including correct previous-screen tracking across multiple navigations.
void main() {
  testWidgets('pushing a named route via go_router fires onScreenView',
      (tester) async {
    final events = <_Ev>[];
    final observer = ProductPilotGoRouterObserver(
      onScreenView: (n, p) => events.add(_Ev(n, p)),
    );
    final router = GoRouter(
      observers: [observer],
      initialLocation: '/',
      routes: [
        GoRoute(
            path: '/', name: 'home', builder: (_, __) => const _Page('home')),
        GoRoute(
            path: '/profile',
            name: 'profile',
            builder: (_, __) => const _Page('profile')),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(events, isNotEmpty, reason: 'initial route should fire');
    final firstName = events.first.name;

    router.go('/profile');
    await tester.pumpAndSettle();

    expect(events.length, greaterThanOrEqualTo(2));
    final last = events.last;
    // go_router populates Page.name with the route's `name` argument.
    expect(last.name, isNot(equals(firstName)));
  });

  test('replacing a route fires onScreenView via didReplace', () {
    final events = <_Ev>[];
    final observer = ProductPilotGoRouterObserver(
      onScreenView: (n, p) => events.add(_Ev(n, p)),
    );
    final oldRoute = _FakeRoute('old');
    final newRoute = _FakeRoute('new');
    observer.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    expect(events, hasLength(1));
    expect(events.single.name, equals('new'));
  });

  test('previous screen name is tracked across multiple navigations', () {
    final events = <_Ev>[];
    final observer = ProductPilotGoRouterObserver(
      onScreenView: (n, p) => events.add(_Ev(n, p)),
    );
    observer.didPush(_FakeRoute('A'), null);
    observer.didPush(_FakeRoute('B'), _FakeRoute('A'));
    observer.didPush(_FakeRoute('C'), _FakeRoute('B'));

    expect(events.map((e) => e.name), equals(['A', 'B', 'C']));
    expect(events.map((e) => e.previous), equals([null, 'A', 'B']));
  });

  test('routes without a name do not fire onScreenView', () {
    final events = <_Ev>[];
    final observer = ProductPilotGoRouterObserver(
      onScreenView: (n, p) => events.add(_Ev(n, p)),
    );
    observer.didPush(_FakeRoute(null), null);
    expect(events, isEmpty);
  });
}

class _Ev {
  _Ev(this.name, this.previous);
  final String name;
  final String? previous;
}

class _Page extends StatelessWidget {
  const _Page(this.label);
  final String label;
  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Center(child: Text(label)));
}

class _FakeRoute extends Route<dynamic> {
  _FakeRoute(this._name);
  final String? _name;
  @override
  RouteSettings get settings => RouteSettings(name: _name);
}
