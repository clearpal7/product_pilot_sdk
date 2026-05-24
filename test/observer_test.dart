import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:product_pilot_sdk/product_pilot.dart';

class _MockClient extends Mock implements http.Client {}

class _FakeUri extends Fake implements Uri {}

// SDK-008 + SDK-011 (LLD §19.1 case 5):
// NavigatorObserver didPush → screen_view 이벤트 생성.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(_FakeUri());
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  // shutdown is invoked at the end of each test body.


  testWidgets('NavigatorObserver emits screen_view on didPush', (tester) async {
    final client = _MockClient();
    when(() => client.post(any(),
            headers: any(named: "headers"), body: any(named: "body")))
        .thenAnswer((_) async => http.Response(
              jsonEncode({"accepted": 0, "duplicated": 0, "rejected": 0}),
              200,
            ));

    await ProductPilot.init(
      projectKey: "pk_test",
      httpClient: client,
      config: const ProductPilotConfig(
        batchSize: 1000,
        flushIntervalSeconds: 3600,
        autoTrackSessions: false,
        autoTrackErrors: false,
      ),
    );
    final c = ProductPilot.debugInstance!;
    final observer = ProductPilotNavigatorObserver();

    await tester.pumpWidget(MaterialApp(
      navigatorObservers: [observer],
      home: const _A(),
      routes: {
        '/b': (_) => const _B(),
      },
    ));

    // Initial push records 'HomeA'
    await tester.pumpAndSettle();
    // Navigate
    final navState = tester.state<NavigatorState>(find.byType(Navigator));
    navState.pushNamed('/b');
    await tester.pumpAndSettle();

    final events = c.debugQueue.snapshot();
    final screenViews =
        events.where((e) => e.eventName == "screen_view").toList();
    expect(screenViews, isNotEmpty);

    // The most-recent screen_view must reference '/b'.
    expect(screenViews.last.properties?["screenName"], equals("/b"));

    // Shutdown inside the test body so the periodic flush timer is cancelled
    // before the widget test framework checks for pending timers.
    await ProductPilot.shutdown();
  });
}

class _A extends StatelessWidget {
  const _A();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: Text("A")));
}

class _B extends StatelessWidget {
  const _B();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: Text("B")));
}
