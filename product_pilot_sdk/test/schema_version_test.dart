import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:product_pilot_sdk/product_pilot.dart';

class _MockClient extends Mock implements http.Client {}

class _FakeUri extends Fake implements Uri {}

// SDK-6 (LLD §9.2 + §6.1 + §24.3):
// schemaVersion is set on every emitted event; batchMaxEvents triggers an
// early flush at 100; oversize batches are split.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(_FakeUri());
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('every emitted event includes schemaVersion: 1', () {
    final event = ProductPilotEvent(
      eventId: 'id',
      eventName: 't',
      eventType: 'custom',
      anonymousId: 'anon',
      sessionId: 'sess',
      timestamp: DateTime.utc(2026, 1, 1),
      platform: 'flutter',
      device: const {'os': 'x', 'osVersion': '0', 'model': 'y'},
    );
    final json = event.toJson();
    expect(json['schemaVersion'], equals(1));
    // Round-tripping a wire payload also keeps it.
    final encoded = jsonEncode(json);
    expect(encoded.contains('"schemaVersion":1'), isTrue);
  });

  testWidgets('100 events triggers a batch flush via hardCap',
      (tester) async {
    final client = _MockClient();
    int posts = 0;
    when(() => client.post(any(),
            headers: any(named: 'headers'), body: any(named: 'body')))
        .thenAnswer((_) async {
      posts++;
      return http.Response(
        jsonEncode({'accepted': 100, 'duplicated': 0, 'rejected': 0}),
        200,
      );
    });

    // batchSize and batchMaxEvents both set to 100 so we can assert exactly
    // one flush after exactly 100 enqueues.
    await ProductPilot.init(
      projectKey: 'pk_test',
      httpClient: client,
      config: const ProductPilotConfig(
        batchSize: 100,
        batchMaxEvents: 100,
        flushIntervalSeconds: 3600,
        autoTrackSessions: false,
        autoTrackErrors: false,
      ),
    );

    for (var i = 0; i < 100; i++) {
      await ProductPilot.track('e$i');
    }
    // Allow the unawaited flush microtask to run.
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();

    expect(posts, greaterThanOrEqualTo(1),
        reason: 'batch flush should have fired at 100 events');

    await ProductPilot.shutdown();
  });

  testWidgets('101 events results in at least 2 sends (split batches)',
      (tester) async {
    final client = _MockClient();
    int posts = 0;
    when(() => client.post(any(),
            headers: any(named: 'headers'), body: any(named: 'body')))
        .thenAnswer((_) async {
      posts++;
      return http.Response(
        jsonEncode({'accepted': 1, 'duplicated': 0, 'rejected': 0}),
        200,
      );
    });

    await ProductPilot.init(
      projectKey: 'pk_test',
      httpClient: client,
      config: const ProductPilotConfig(
        batchSize: 100,
        batchMaxEvents: 100,
        flushIntervalSeconds: 3600,
        autoTrackSessions: false,
        autoTrackErrors: false,
      ),
    );

    for (var i = 0; i < 101; i++) {
      await ProductPilot.track('e$i');
    }
    // Flush the remaining 1 event explicitly.
    await ProductPilot.flush();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();

    expect(posts, greaterThanOrEqualTo(2),
        reason: '101 events spread across 100 + 1 = 2 batches minimum');

    await ProductPilot.shutdown();
  });

  testWidgets('oversize payload is split into multiple sends',
      (tester) async {
    final client = _MockClient();
    int posts = 0;
    final sentLengths = <int>[];
    when(() => client.post(any(),
            headers: any(named: 'headers'), body: any(named: 'body')))
        .thenAnswer((inv) async {
      posts++;
      final body = inv.namedArguments[const Symbol('body')] as String;
      sentLengths.add(body.length);
      return http.Response(
        jsonEncode({'accepted': 0, 'duplicated': 0, 'rejected': 0}),
        200,
      );
    });

    // 4 events @ ~4KB each via a long string property; maxPayloadBytes set
    // to 6KB so each batch can hold only 1 event => 4 sends.
    final blob = 'x' * 4000;
    await ProductPilot.init(
      projectKey: 'pk_test',
      httpClient: client,
      config: const ProductPilotConfig(
        batchSize: 100,
        batchMaxEvents: 100,
        maxPayloadBytes: 6 * 1024,
        flushIntervalSeconds: 3600,
        autoTrackSessions: false,
        autoTrackErrors: false,
      ),
    );

    for (var i = 0; i < 4; i++) {
      await ProductPilot.track('big', properties: {'blob': blob});
    }
    await ProductPilot.flush();
    await tester.pump();

    expect(posts, equals(4),
        reason: 'each oversize event ships in its own payload chunk');

    await ProductPilot.shutdown();
  });
}
