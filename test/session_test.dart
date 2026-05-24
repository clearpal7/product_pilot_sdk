import 'package:flutter_test/flutter_test.dart';

import 'package:product_pilot_sdk/src/tracker/session_manager.dart';

// SDK-003/009 + SDK-011 (LLD §19.1 case 6):
// background 전환 시 session_end 생성, 30분 후 foreground 복귀 시 새 세션.
void main() {
  test('startSession emits session_start once', () {
    final events = <_Ev>[];
    DateTime t = DateTime.utc(2026, 1, 1, 10);
    final sm = SessionManager(
      sessionTimeout: const Duration(minutes: 30),
      clock: () => t,
      emit: (n, p) => events.add(_Ev(n, p)),
    );
    sm.startSession();
    expect(events.where((e) => e.name == "session_start").length, equals(1));
  });

  test('onBackground emits session_end', () {
    final events = <_Ev>[];
    DateTime t = DateTime.utc(2026, 1, 1, 10);
    final sm = SessionManager(
      sessionTimeout: const Duration(minutes: 30),
      clock: () => t,
      emit: (n, p) => events.add(_Ev(n, p)),
    );
    sm.startSession();
    t = t.add(const Duration(seconds: 12));
    sm.onBackground();
    final ends = events.where((e) => e.name == "session_end").toList();
    expect(ends.length, equals(1));
    expect(ends.first.props["durationSeconds"], equals(12));
  });

  test('foreground after >30min creates a new session', () {
    final events = <_Ev>[];
    DateTime t = DateTime.utc(2026, 1, 1, 10);
    final sm = SessionManager(
      sessionTimeout: const Duration(minutes: 30),
      clock: () => t,
      emit: (n, p) => events.add(_Ev(n, p)),
    );
    sm.startSession();
    final firstSession = sm.getCurrentSessionId();

    // Go to background.
    t = t.add(const Duration(minutes: 1));
    sm.onBackground();

    // 31 min later, come back.
    t = t.add(const Duration(minutes: 31));
    sm.onForeground();

    expect(sm.getCurrentSessionId(), isNot(equals(firstSession)));
    final starts = events.where((e) => e.name == "session_start").toList();
    expect(starts.length, equals(2));
  });

  test('foreground within 30min does NOT create new session', () {
    final events = <_Ev>[];
    DateTime t = DateTime.utc(2026, 1, 1, 10);
    final sm = SessionManager(
      sessionTimeout: const Duration(minutes: 30),
      clock: () => t,
      emit: (n, p) => events.add(_Ev(n, p)),
    );
    sm.startSession();
    final firstSession = sm.getCurrentSessionId();

    t = t.add(const Duration(minutes: 1));
    sm.onBackground();
    t = t.add(const Duration(minutes: 5));
    sm.onForeground();

    expect(sm.getCurrentSessionId(), equals(firstSession));
    final starts = events.where((e) => e.name == "session_start").toList();
    expect(starts.length, equals(1));
  });
}

class _Ev {
  final String name;
  final Map<String, dynamic> props;
  _Ev(this.name, this.props);
}
