import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:product_pilot_sdk/product_pilot.dart';

class _MockClient extends Mock implements http.Client {}

class _FakeUri extends Fake implements Uri {}

// SDK-7 (LLD §6.1 + §21):
// Discovery state is server-pushed via batch ACK. While off, auto events
// must NOT be enqueued; manual track() must still work.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(_FakeUri());
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  http.Response ack({
    bool? discoveryMode,
    String? discoveryEndsAt,
  }) {
    final body = <String, dynamic>{
      'accepted': 1,
      'duplicated': 0,
      'rejected': 0,
    };
    if (discoveryMode != null) body['discoveryMode'] = discoveryMode;
    if (discoveryEndsAt != null) body['discoveryEndsAt'] = discoveryEndsAt;
    return http.Response(jsonEncode(body), 200);
  }

  testWidgets('initial state: isDiscoveryActive is true', (tester) async {
    final client = _MockClient();
    when(() => client.post(any(),
            headers: any(named: 'headers'), body: any(named: 'body')))
        .thenAnswer((_) async => ack());

    await ProductPilot.init(
      projectKey: 'pk_test',
      httpClient: client,
      config: const ProductPilotConfig(
        batchSize: 1000,
        flushIntervalSeconds: 3600,
        autoTrackSessions: false,
        autoTrackErrors: false,
      ),
    );
    expect(ProductPilot.isDiscoveryActive, isTrue);
    expect(ProductPilot.discoveryEndsAt, isNull);
    await ProductPilot.shutdown();
  });

  testWidgets('ACK with discoveryMode:false flips isDiscoveryActive off',
      (tester) async {
    final client = _MockClient();
    when(() => client.post(any(),
            headers: any(named: 'headers'), body: any(named: 'body')))
        .thenAnswer((_) async => ack(
              discoveryMode: false,
              discoveryEndsAt: '2026-06-01T00:00:00.000Z',
            ));

    await ProductPilot.init(
      projectKey: 'pk_test',
      httpClient: client,
      config: const ProductPilotConfig(
        batchSize: 1,
        flushIntervalSeconds: 3600,
        autoTrackSessions: false,
        autoTrackErrors: false,
      ),
    );
    // batchSize=1 triggers immediate flush.
    await ProductPilot.track('first');
    // Allow the async flush to run.
    await ProductPilot.flush();
    await tester.pump();

    expect(ProductPilot.isDiscoveryActive, isFalse);
    expect(ProductPilot.discoveryEndsAt, isNotNull);
    expect(ProductPilot.discoveryEndsAt!.toUtc().year, equals(2026));

    await ProductPilot.shutdown();
  });

  testWidgets(
      'after discovery off, navigator-observer triggers do NOT enqueue events',
      (tester) async {
    final client = _MockClient();
    when(() => client.post(any(),
            headers: any(named: 'headers'), body: any(named: 'body')))
        .thenAnswer((_) async => ack(discoveryMode: false));

    await ProductPilot.init(
      projectKey: 'pk_test',
      httpClient: client,
      config: const ProductPilotConfig(
        batchSize: 1,
        flushIntervalSeconds: 3600,
        autoTrackSessions: false,
        autoTrackErrors: false,
      ),
    );
    final c = ProductPilot.debugInstance!;

    // Trigger one batch to receive discoveryMode=false.
    await ProductPilot.track('seed');
    await ProductPilot.flush();
    await tester.pump();
    expect(c.isDiscoveryActive, isFalse);

    final qBefore = c.queueLength;
    // Now drive a navigator push — auto path should be dropped.
    final observer = ProductPilotNavigatorObserver();
    await tester.pumpWidget(MaterialApp(
      navigatorObservers: [observer],
      home: const _A(),
      routes: {'/b': (_) => const _B()},
    ));
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/b');
    await tester.pumpAndSettle();

    expect(c.queueLength, equals(qBefore),
        reason: 'auto screen_view should be suppressed while discovery off');

    await ProductPilot.shutdown();
  });

  testWidgets(
      'after discovery off, ProductPilot.track() STILL enqueues events',
      (tester) async {
    final client = _MockClient();
    // Capture every payload posted so we can inspect which events shipped.
    final shipped = <String>[];
    when(() => client.post(any(),
            headers: any(named: 'headers'), body: any(named: 'body')))
        .thenAnswer((inv) async {
      shipped.add(inv.namedArguments[const Symbol('body')] as String);
      return ack(discoveryMode: false);
    });

    await ProductPilot.init(
      projectKey: 'pk_test',
      httpClient: client,
      config: const ProductPilotConfig(
        batchSize: 1,
        flushIntervalSeconds: 3600,
        autoTrackSessions: false,
        autoTrackErrors: false,
      ),
    );
    final c = ProductPilot.debugInstance!;
    await ProductPilot.track('seed');
    await ProductPilot.flush();
    await tester.pump();
    expect(c.isDiscoveryActive, isFalse);

    // Manual track must bypass the gate. With batchSize=1 the event is
    // immediately flushed, so we assert by inspecting the shipped payload.
    await ProductPilot.track('manual_click', properties: {'kind': 'cta'});
    await ProductPilot.flush();
    await tester.pump();

    expect(shipped.any((b) => b.contains('manual_click')), isTrue,
        reason: 'manual track must bypass the discovery gate and ship');

    await ProductPilot.shutdown();
  });

  testWidgets(
      'subsequent ACK with discoveryMode:true re-enables auto emission',
      (tester) async {
    final client = _MockClient();
    int callCount = 0;
    when(() => client.post(any(),
            headers: any(named: 'headers'), body: any(named: 'body')))
        .thenAnswer((_) async {
      callCount++;
      // 1st ACK turns it off; 2nd turns it back on.
      return callCount == 1
          ? ack(discoveryMode: false)
          : ack(discoveryMode: true);
    });

    await ProductPilot.init(
      projectKey: 'pk_test',
      httpClient: client,
      config: const ProductPilotConfig(
        batchSize: 1,
        flushIntervalSeconds: 3600,
        autoTrackSessions: false,
        autoTrackErrors: false,
      ),
    );
    final c = ProductPilot.debugInstance!;

    await ProductPilot.track('seed1');
    await ProductPilot.flush();
    await tester.pump();
    expect(c.isDiscoveryActive, isFalse);

    await ProductPilot.track('seed2');
    await ProductPilot.flush();
    await tester.pump();
    expect(c.isDiscoveryActive, isTrue);

    await ProductPilot.shutdown();
  });

  testWidgets('discoveryEndsAt is exposed as DateTime?', (tester) async {
    final client = _MockClient();
    when(() => client.post(any(),
            headers: any(named: 'headers'), body: any(named: 'body')))
        .thenAnswer((_) async => ack(
              discoveryMode: false,
              discoveryEndsAt: '2026-12-31T23:59:59.000Z',
            ));

    await ProductPilot.init(
      projectKey: 'pk_test',
      httpClient: client,
      config: const ProductPilotConfig(
        batchSize: 1,
        flushIntervalSeconds: 3600,
        autoTrackSessions: false,
        autoTrackErrors: false,
      ),
    );
    await ProductPilot.track('a');
    await ProductPilot.flush();
    await tester.pump();

    final endsAt = ProductPilot.discoveryEndsAt;
    expect(endsAt, isA<DateTime>());
    expect(endsAt!.toUtc().year, equals(2026));
    expect(endsAt.toUtc().month, equals(12));

    await ProductPilot.shutdown();
  });
}

class _A extends StatelessWidget {
  const _A();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: Text('A')));
}

class _B extends StatelessWidget {
  const _B();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: Text('B')));
}
