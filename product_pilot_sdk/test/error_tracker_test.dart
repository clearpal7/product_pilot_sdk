import 'package:flutter_test/flutter_test.dart';

import 'package:product_pilot_sdk/src/tracker/error_tracker.dart';

// SDK-012: ErrorTracker emits error_occurred + throttles to 5/min.
void main() {
  test('capture emits error_occurred with errorType/message/stack', () {
    final events = <_Ev>[];
    final tracker = ErrorTracker(
      emit: (n, p) => events.add(_Ev(n, p)),
      clock: () => DateTime.utc(2026, 1, 1),
    );
    try {
      throw StateError("boom");
    } catch (e, st) {
      tracker.capture(e, st);
    }
    expect(events.length, equals(1));
    expect(events.first.name, equals("error_occurred"));
    expect(events.first.props["errorType"], equals("StateError"));
    expect(events.first.props["message"], contains("boom"));
    expect(events.first.props["stackTrace"], isNotNull);
  });

  test('throttles to a maximum of 5 errors per minute', () {
    final events = <_Ev>[];
    var t = DateTime.utc(2026, 1, 1);
    final tracker = ErrorTracker(
      emit: (n, p) => events.add(_Ev(n, p)),
      clock: () => t,
    );

    for (var i = 0; i < 10; i++) {
      tracker.capture(StateError("e$i"));
    }
    expect(events.length, equals(5));

    // After 61 seconds, throttle window resets.
    t = t.add(const Duration(seconds: 61));
    tracker.capture(StateError("after"));
    expect(events.length, equals(6));
  });
}

class _Ev {
  final String name;
  final Map<String, dynamic> props;
  _Ev(this.name, this.props);
}
