import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';

import 'package:product_pilot_sdk/src/core/event_sender.dart';
import 'package:product_pilot_sdk/src/core/retry_policy.dart';
import 'package:product_pilot_sdk/src/model/product_pilot_event.dart';

class _MockClient extends Mock implements http.Client {}

class _FakeUri extends Fake implements Uri {}

// SDK-007 + SDK-011 (LLD §19.1 case 4):
// 네트워크 실패 시 3회 재시도 + exponential backoff 확인.
void main() {
  setUpAll(() {
    registerFallbackValue(_FakeUri());
  });

  ProductPilotEvent makeEvent() => ProductPilotEvent(
        eventId: "id1",
        eventName: "t",
        eventType: "custom",
        anonymousId: "anon",
        sessionId: "session",
        timestamp: DateTime.utc(2026, 1, 1),
        platform: "flutter",
        device: const {"os": "x", "osVersion": "0", "model": "y"},
      );

  test('retries 3 times on 500 then fails', () async {
    final client = _MockClient();
    var calls = 0;
    when(() => client.post(any(),
            headers: any(named: "headers"), body: any(named: "body")))
        .thenAnswer((_) async {
      calls++;
      return http.Response("server err", 500);
    });

    final waits = <Duration>[];
    final sender = EventSender(
      endpoint: "https://e.example.com",
      projectKey: "pk",
      httpClient: client,
      retryPolicy: RetryPolicy(
        maxAttempts: 3,
        initialBackoff: const Duration(milliseconds: 10),
        multiplier: 2,
        maxBackoff: const Duration(milliseconds: 100),
        sleep: (d) async {
          waits.add(d);
        },
      ),
    );

    final result = await sender.send([makeEvent()]);
    expect(result.success, isFalse);
    expect(calls, equals(3));
    // Two waits between three attempts.
    expect(waits.length, equals(2));
    // Exponential growth: 10ms, then 20ms
    expect(waits[0].inMilliseconds, equals(10));
    expect(waits[1].inMilliseconds, equals(20));
  });

  test('does NOT retry on 400 (non-retryable)', () async {
    final client = _MockClient();
    var calls = 0;
    when(() => client.post(any(),
            headers: any(named: "headers"), body: any(named: "body")))
        .thenAnswer((_) async {
      calls++;
      return http.Response("bad", 400);
    });

    final sender = EventSender(
      endpoint: "https://e.example.com",
      projectKey: "pk",
      httpClient: client,
      retryPolicy: RetryPolicy(
        maxAttempts: 3,
        initialBackoff: const Duration(milliseconds: 1),
        sleep: (_) async {},
      ),
    );
    final result = await sender.send([makeEvent()]);
    expect(result.success, isFalse);
    expect(calls, equals(1));
  });

  test('200 returns parsed counts and stops retry', () async {
    final client = _MockClient();
    var calls = 0;
    when(() => client.post(any(),
            headers: any(named: "headers"), body: any(named: "body")))
        .thenAnswer((_) async {
      calls++;
      return http.Response(
        jsonEncode({"accepted": 2, "duplicated": 0, "rejected": 0}),
        200,
      );
    });

    final sender = EventSender(
      endpoint: "https://e.example.com",
      projectKey: "pk",
      httpClient: client,
    );
    final result = await sender.send([makeEvent(), makeEvent()]);
    expect(result.success, isTrue);
    expect(result.accepted, equals(2));
    expect(calls, equals(1));
  });

  test('sends required headers including X-Project-Key', () async {
    final client = _MockClient();
    Map<String, String>? capturedHeaders;
    when(() => client.post(any(),
            headers: any(named: "headers"), body: any(named: "body")))
        .thenAnswer((inv) async {
      capturedHeaders =
          inv.namedArguments[const Symbol("headers")] as Map<String, String>?;
      return http.Response(
        jsonEncode({"accepted": 1, "duplicated": 0, "rejected": 0}),
        200,
      );
    });

    final sender = EventSender(
      endpoint: "https://e.example.com",
      projectKey: "pk_live_xxx",
      httpClient: client,
    );
    await sender.send([makeEvent()]);
    expect(capturedHeaders, isNotNull);
    expect(capturedHeaders!["X-Project-Key"], equals("pk_live_xxx"));
    expect(capturedHeaders!["X-SDK-Name"], equals("product-pilot-flutter"));
    expect(capturedHeaders!["X-SDK-Version"], isNotEmpty);
    expect(capturedHeaders!["Content-Type"], equals("application/json"));
  });
}
