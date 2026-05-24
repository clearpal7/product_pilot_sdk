import 'package:flutter/widgets.dart';

// SDK-3: ProductPilotLifecycleObserver per LLD §6.3
//
// Thin WidgetsBindingObserver wrapper that fires `app_opened` /
// `app_backgrounded` events into the host tracker callback. Session start /
// end remain the responsibility of `SessionManager`.
class ProductPilotLifecycleObserver with WidgetsBindingObserver {
  ProductPilotLifecycleObserver({required this.onLifecycleEvent});

  /// Receives ("app_opened" | "app_backgrounded", properties).
  final void Function(String name, Map<String, dynamic> properties)
      onLifecycleEvent;

  bool _attached = false;

  /// Registers this observer with the Flutter binding. Safe in tests:
  /// failures are swallowed if the binding is unavailable.
  void attach() {
    if (_attached) return;
    try {
      WidgetsBinding.instance.addObserver(this);
      _attached = true;
    } catch (_) {
      // In test environments without an initialised binding, skip silently.
    }
  }

  void detach() {
    if (!_attached) return;
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    _attached = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        onLifecycleEvent('app_opened', <String, dynamic>{});
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
        onLifecycleEvent('app_backgrounded', <String, dynamic>{});
        break;
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        // intentionally ignored per LLD §6.3.
        break;
    }
  }
}
