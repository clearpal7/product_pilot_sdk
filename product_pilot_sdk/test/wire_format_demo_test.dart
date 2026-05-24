// Dumps the exact JSON wire format the SDK emits on the network so we can
// verify it against the running backend out of band.
//
// Run with: flutter test test/wire_format_demo_test.dart

@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:product_pilot_sdk/product_pilot.dart';

void main() {
  test('SDK wire format dump', () {
    final event = ProductPilotEvent(
      eventId: 'evt_demo_abc123',
      eventName: 'sdk_smoke_track_a',
      eventType: 'custom',
      anonymousId: 'anon_demo_xyz',
      sessionId: 'ses_demo_001',
      timestamp: DateTime.parse('2026-05-24T00:00:00Z'),
      platform: 'flutter',
      device: {'os': 'iOS', 'osVersion': '17.0', 'model': 'iPhone15,2'},
      appVersion: '1.0.0',
      properties: {'source': 'wire_demo', 'value': 42},
    );

    final batch = {
      'events': [event.toJson()],
    };

    // ignore: avoid_print
    print('=== SDK BATCH BODY ===');
    // ignore: avoid_print
    print(const JsonEncoder.withIndent('  ').convert(batch));
    // ignore: avoid_print
    print('=== END ===');

    expect(event.toJson()['schemaVersion'], equals(1));
    expect(event.toJson()['timestamp'], equals('2026-05-24T00:00:00.000Z'));
    expect(event.toJson()['eventId'], equals('evt_demo_abc123'));
    expect(event.toJson()['eventName'], equals('sdk_smoke_track_a'));
  });
}
