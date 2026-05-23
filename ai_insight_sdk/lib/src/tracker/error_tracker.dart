import 'package:flutter/foundation.dart';

// SDK-012: ErrorTracker per LLD §2.1
//
// Hooks into `FlutterError.onError` and `PlatformDispatcher.onError` to emit
// `error_occurred` events. Throttles to a max of 5 events per minute to avoid
// flooding the queue during error storms.
typedef ErrorEventEmitter = void Function(
  String eventName,
  Map<String, dynamic> properties,
);

class ErrorTracker {
  static const int _maxPerMinute = 5;
  static const int _stackByteCap = 2048;
  static const int _stackFrameCap = 10;

  final ErrorEventEmitter emit;
  final DateTime Function() now;

  FlutterExceptionHandler? _previousFlutterHandler;
  bool Function(Object, StackTrace)? _previousPlatformHandler;
  bool _attached = false;

  final List<DateTime> _recentTimestamps = <DateTime>[];

  ErrorTracker({required this.emit, DateTime Function()? clock})
      : now = clock ?? DateTime.now;

  /// Installs error handlers. Safe to call multiple times.
  void attach() {
    if (_attached) return;
    _attached = true;

    _previousFlutterHandler = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      _capture(
        details.exception,
        details.stack,
        contextDescription: details.context?.toDescription(),
        library: details.library,
      );
      // Preserve default behaviour.
      try {
        _previousFlutterHandler?.call(details);
      } catch (_) {
        FlutterError.presentError(details);
      }
    };

    _previousPlatformHandler = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      _capture(error, stack);
      try {
        return _previousPlatformHandler?.call(error, stack) ?? true;
      } catch (_) {
        return true;
      }
    };
  }

  /// Removes hooks. Test helper.
  void detach() {
    if (!_attached) return;
    _attached = false;
    FlutterError.onError = _previousFlutterHandler;
    PlatformDispatcher.instance.onError = _previousPlatformHandler;
    _previousFlutterHandler = null;
    _previousPlatformHandler = null;
  }

  /// Public capture API (used by tests or manual reporting).
  void capture(Object error, [StackTrace? stack]) {
    _capture(error, stack);
  }

  void _capture(
    Object error,
    StackTrace? stack, {
    String? contextDescription,
    String? library,
  }) {
    try {
      if (!_admit()) return;
      final stackStr = _trimStack(stack);
      final props = <String, dynamic>{
        "errorType": error.runtimeType.toString(),
        "message": error.toString(),
        if (stackStr != null) "stackTrace": stackStr,
        if (contextDescription != null) "context": contextDescription,
        if (library != null) "library": library,
      };
      emit("error_occurred", props);
    } catch (_) {
      // Never crash the host app.
    }
  }

  bool _admit() {
    final current = now();
    final cutoff = current.subtract(const Duration(minutes: 1));
    _recentTimestamps.removeWhere((t) => t.isBefore(cutoff));
    if (_recentTimestamps.length >= _maxPerMinute) return false;
    _recentTimestamps.add(current);
    return true;
  }

  String? _trimStack(StackTrace? stack) {
    if (stack == null) return null;
    final lines = stack.toString().split("\n");
    final limited = lines.length > _stackFrameCap
        ? lines.sublist(0, _stackFrameCap)
        : lines;
    var joined = limited.join("\n");
    if (joined.length > _stackByteCap) {
      joined = joined.substring(0, _stackByteCap);
    }
    return joined;
  }
}
