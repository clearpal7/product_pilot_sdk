// SDK-008: ScreenTracker per LLD §6.6
//
// Records the currently-active screen and emits `screen_view` on enter and
// `screen_duration` on exit (when the previous screen had a known timestamp).
typedef ScreenEventEmitter = void Function(
  String eventName,
  Map<String, dynamic> properties,
);

class ScreenTracker {
  final ScreenEventEmitter emit;
  final DateTime Function() now;

  String? _currentScreen;
  String? _previousScreen;
  DateTime? _enteredAt;

  ScreenTracker({required this.emit, DateTime Function()? clock})
      : now = clock ?? DateTime.now;

  String? get currentScreen => _currentScreen;
  String? get previousScreen => _previousScreen;

  /// Emit `screen_view` and start timing the new screen.
  /// Also emits `screen_duration` for the previous screen if timing exists.
  void onScreenEnter(String screenName) {
    final entered = now();

    // Emit duration for previous screen first.
    if (_currentScreen != null && _enteredAt != null) {
      final durationSeconds = entered.difference(_enteredAt!).inSeconds;
      emit("screen_duration", {
        "screenName": _currentScreen,
        "durationSeconds": durationSeconds,
      });
    }

    _previousScreen = _currentScreen;
    _currentScreen = screenName;
    _enteredAt = entered;

    emit("screen_view", {
      "screenName": screenName,
      "previousScreen": _previousScreen,
    });
  }

  /// Emit `screen_duration` for the current screen without entering a new one.
  void onScreenExit() {
    if (_currentScreen == null || _enteredAt == null) return;
    final exited = now();
    final durationSeconds = exited.difference(_enteredAt!).inSeconds;
    emit("screen_duration", {
      "screenName": _currentScreen,
      "durationSeconds": durationSeconds,
    });
    _previousScreen = _currentScreen;
    _currentScreen = null;
    _enteredAt = null;
  }
}
