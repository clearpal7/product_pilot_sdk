import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:product_pilot_sdk/product_pilot.dart';

class _MockClient extends Mock implements http.Client {}

class _FakeUri extends Fake implements Uri {}

// SDK-004 + SDK-011 (LLD §19.1 case 2):
// track 호출 시 queue 적재 확인.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(_FakeUri());
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  // shutdown is invoked at the end of each test body so the periodic flush
  // timer is cancelled inside the test zone.


  test('track adds an event to the in-memory queue', () async {
    final client = _MockClient();
    when(() => client.post(
          any(),
          headers: any(named: "headers"),
          body: any(named: "body"),
        )).thenAnswer((_) async => http.Response(
          jsonEncode({"accepted": 0, "duplicated": 0, "rejected": 0}),
          200,
        ));

    await ProductPilot.init(
      projectKey: "pk_test",
      httpClient: client,
      config: const ProductPilotConfig(
        batchSize: 100,
        flushIntervalSeconds: 3600,
        autoTrackSessions: false,
        autoTrackErrors: false,
      ),
    );
    final c = ProductPilot.debugInstance!;

    final before = c.queueLength;
    await ProductPilot.track("button_clicked", properties: {"label": "ok"});
    expect(c.queueLength, equals(before + 1));

    // Verify event content.
    final snapshot = c.debugQueue.snapshot();
    final last = snapshot.last;
    expect(last.eventName, equals("button_clicked"));
    expect(last.eventType, equals("custom"));
    expect(last.platform, equals("flutter"));
    expect(last.anonymousId, isNotEmpty);
    expect(last.properties?["label"], equals("ok"));

    await ProductPilot.shutdown();
  });
}
