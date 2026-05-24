import 'package:uuid/uuid.dart';

// SDK-003 + SDK-009: SessionManager per LLD §6.5
//
// Emits session_start / session_end events via the supplied callback. A new
// session is created when the app returns to foreground after spending more
// than `sessionTimeout` in the background.
typedef SessionEventEmitter = void Function(
  String eventName,
  Map<String, dynamic> properties,
);

class SessionManager {
  final Duration sessionTimeout;
  final SessionEventEmitter emit;
  final DateTime Function() now;
  final Uuid _uuid;

  String _currentSessionId;
  DateTime _sessionStartedAt;
  DateTime _lastForegroundAt;
  DateTime? _lastBackgroundAt;
  bool _hasStartedFirstSession = false;

  SessionManager({
    required this.sessionTimeout,
    required this.emit,
    DateTime Function()? clock,
    Uuid? uuid,
  })  : now = clock ?? DateTime.now,
        _uuid = uuid ?? const Uuid(),
        _currentSessionId = (uuid ?? const Uuid()).v4(),
        _sessionStartedAt = (clock ?? DateTime.now)(),
        _lastForegroundAt = (clock ?? DateTime.now)();

  String getCurrentSessionId() => _currentSessionId;
  DateTime get sessionStartedAt => _sessionStartedAt;
  DateTime get lastForegroundAt => _lastForegroundAt;
  DateTime? get lastBackgroundAt => _lastBackgroundAt;

  /// Emits session_start. Called once after init() of the SDK.
  void startSession() {
    _currentSessionId = _uuid.v4();
    _sessionStartedAt = now();
    _lastForegroundAt = _sessionStartedAt;
    _hasStartedFirstSession = true;
    emit("session_start", {
      "sessionId": _currentSessionId,
      "startedAt": _sessionStartedAt.toUtc().toIso8601String(),
    });
  }

  /// Emits session_end for the current session.
  void endSession() {
    final endedAt = now();
    final durationSeconds = endedAt.difference(_sessionStartedAt).inSeconds;
    emit("session_end", {
      "sessionId": _currentSessionId,
      "endedAt": endedAt.toUtc().toIso8601String(),
      "durationSeconds": durationSeconds,
    });
  }

  /// Called when the app returns to foreground.
  void onForeground() {
    final current = now();
    final last = _lastBackgroundAt;
    if (last != null && current.difference(last) > sessionTimeout) {
      // Session timed out -> new session.
      startSession();
    } else if (!_hasStartedFirstSession) {
      startSession();
    } else {
      _lastForegroundAt = current;
    }
    _lastBackgroundAt = null;
  }

  /// Called when the app goes to background. Emits session_end per LLD §6.5.
  void onBackground() {
    _lastBackgroundAt = now();
    endSession();
  }
}
