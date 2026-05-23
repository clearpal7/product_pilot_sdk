import 'package:flutter_test/flutter_test.dart';

import 'package:product_pilot_sdk/src/core/event_queue.dart';
import 'package:product_pilot_sdk/src/model/product_pilot_event.dart';

// SDK-005 + SDK-011 (LLD §19.1 case 3):
// batchSize 도달 시 flush 트리거 확인 + maxQueueSize drop.
void main() {
  ProductPilotEvent makeEvent(String id) {
    return ProductPilotEvent(
      eventId: id,
      eventName: "test",
      eventType: "custom",
      anonymousId: "anon",
      sessionId: "session",
      timestamp: DateTime.utc(2026, 1, 1),
      platform: "flutter",
      device: const {"os": "test", "osVersion": "0", "model": "x"},
    );
  }

  test('onBatchReady fires exactly once when batchSize is reached', () {
    int fired = 0;
    final q = EventQueue(
      batchSize: 3,
      maxQueueSize: 100,
      onBatchReady: () => fired++,
    );
    q.enqueue(makeEvent("1"));
    q.enqueue(makeEvent("2"));
    expect(fired, equals(0));
    q.enqueue(makeEvent("3")); // hits batch
    expect(fired, equals(1));
    // Adding more should not fire again until drain + refill.
    q.enqueue(makeEvent("4"));
    expect(fired, equals(1));
  });

  test('drain returns up to n events FIFO and removes them', () {
    final q = EventQueue(batchSize: 100, maxQueueSize: 100);
    for (var i = 0; i < 5; i++) {
      q.enqueue(makeEvent("e$i"));
    }
    final drained = q.drain(3);
    expect(drained.map((e) => e.eventId), equals(["e0", "e1", "e2"]));
    expect(q.length, equals(2));
  });

  test('maxQueueSize drops oldest event when full', () {
    final dropMessages = <String>[];
    final q = EventQueue(
      batchSize: 100,
      maxQueueSize: 3,
      onDrop: (m) => dropMessages.add(m),
    );
    for (var i = 0; i < 5; i++) {
      q.enqueue(makeEvent("e$i"));
    }
    expect(q.length, equals(3));
    final snap = q.snapshot();
    // Oldest two should have been dropped.
    expect(snap.first.eventId, equals("e2"));
    expect(snap.last.eventId, equals("e4"));
    expect(dropMessages.length, equals(2));
  });

  test('prepend places events back at the head respecting maxQueueSize', () {
    final q = EventQueue(batchSize: 100, maxQueueSize: 5);
    q.enqueue(makeEvent("a"));
    q.enqueue(makeEvent("b"));
    q.prepend([makeEvent("x"), makeEvent("y")]);
    final snap = q.snapshot();
    expect(snap.map((e) => e.eventId), equals(["x", "y", "a", "b"]));
  });
}
