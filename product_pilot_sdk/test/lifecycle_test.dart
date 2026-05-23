import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:product_pilot_sdk/src/observer/product_pilot_lifecycle_observer.dart';

// SDK-3 (LLD §6.3):
// ProductPilotLifecycleObserver fires `app_opened` / `app_backgrounded`,
// ignores `detached` / `hidden`, and does not de-dup consecutive resumes.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('fires app_opened on AppLifecycleState.resumed', () {
    final events = <_Ev>[];
    final obs = ProductPilotLifecycleObserver(
      onLifecycleEvent: (n, p) => events.add(_Ev(n, p)),
    );
    obs.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(events, hasLength(1));
    expect(events.single.name, equals('app_opened'));
  });

  test('fires app_backgrounded on AppLifecycleState.paused', () {
    final events = <_Ev>[];
    final obs = ProductPilotLifecycleObserver(
      onLifecycleEvent: (n, p) => events.add(_Ev(n, p)),
    );
    obs.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(events, hasLength(1));
    expect(events.single.name, equals('app_backgrounded'));
  });

  test('fires app_backgrounded on AppLifecycleState.inactive', () {
    final events = <_Ev>[];
    final obs = ProductPilotLifecycleObserver(
      onLifecycleEvent: (n, p) => events.add(_Ev(n, p)),
    );
    obs.didChangeAppLifecycleState(AppLifecycleState.inactive);
    expect(events, hasLength(1));
    expect(events.single.name, equals('app_backgrounded'));
  });

  test('ignores AppLifecycleState.detached and hidden', () {
    final events = <_Ev>[];
    final obs = ProductPilotLifecycleObserver(
      onLifecycleEvent: (n, p) => events.add(_Ev(n, p)),
    );
    obs.didChangeAppLifecycleState(AppLifecycleState.detached);
    obs.didChangeAppLifecycleState(AppLifecycleState.hidden);
    expect(events, isEmpty);
  });

  test('multiple consecutive resumed states still fire (no de-dup)', () {
    final events = <_Ev>[];
    final obs = ProductPilotLifecycleObserver(
      onLifecycleEvent: (n, p) => events.add(_Ev(n, p)),
    );
    obs.didChangeAppLifecycleState(AppLifecycleState.resumed);
    obs.didChangeAppLifecycleState(AppLifecycleState.resumed);
    obs.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(events.where((e) => e.name == 'app_opened').length, equals(3));
  });

  testWidgets('attach/detach toggles registration with WidgetsBinding',
      (tester) async {
    final events = <_Ev>[];
    final obs = ProductPilotLifecycleObserver(
      onLifecycleEvent: (n, p) => events.add(_Ev(n, p)),
    );
    obs.attach();
    // Manually drive the lifecycle through the binding to verify wiring.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(events.where((e) => e.name == 'app_opened'), isNotEmpty);

    final beforeDetach = events.length;
    obs.detach();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    // After detach, no further events should be added.
    expect(events.length, equals(beforeDetach));
  });
}

class _Ev {
  final String name;
  final Map<String, dynamic> props;
  _Ev(this.name, this.props);
}
