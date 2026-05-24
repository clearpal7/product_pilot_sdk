import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../config/product_pilot_config.dart';
import '../model/product_pilot_event.dart';
import '../model/device_info.dart';
import '../model/user_identity.dart';
import '../observer/product_pilot_lifecycle_observer.dart';
import '../tracker/error_tracker.dart';
import '../tracker/screen_tracker.dart';
import '../tracker/session_manager.dart';
import 'event_queue.dart';
import 'event_sender.dart';
import 'local_event_storage.dart';
import 'pii_guard.dart';

// SDK-001 + glue: ProductPilotClient orchestrates all subsystems.
class ProductPilotClient with WidgetsBindingObserver {
  final String projectKey;
  final String? appName;
  final String environment;
  final ProductPilotConfig config;
  final http.Client httpClient;
  final DateTime Function() now;
  final Uuid _uuid;

  late final UserIdentity _identity;
  late final EventQueue _queue;
  late final EventSender _sender;
  late final LocalEventStorage _storage;
  late final SessionManager _session;
  late final ScreenTracker _screen;
  late final ErrorTracker _errorTracker;
  late final ProductPilotLifecycleObserver _lifecycle;
  final PiiGuard _piiGuard;

  Timer? _flushTimer;
  Map<String, dynamic> _userProperties = <String, dynamic>{};
  bool _started = false;
  bool _flushInProgress = false;
  final DeviceInfo _device;

  // SDK-7: Discovery-mode state pushed from server in batch ACK.
  bool _isDiscoveryActive = true;
  DateTime? _discoveryEndsAt;

  ProductPilotClient({
    required this.projectKey,
    required this.config,
    this.appName,
    this.environment = "production",
    http.Client? httpClient,
    DateTime Function()? clock,
    Uuid? uuid,
    DeviceInfo? device,
  })  : httpClient = httpClient ?? http.Client(),
        now = clock ?? DateTime.now,
        _uuid = uuid ?? const Uuid(),
        _device = device ?? DeviceInfo.collect(),
        _piiGuard = PiiGuard(
          onDrop: config.debug
              ? (m) {
                  // ignore: avoid_print
                  print("[ProductPilot] $m");
                }
              : null,
        );

  bool get started => _started;
  int get queueLength => _queue.length;
  String get anonymousId => _identity.anonymousId;
  String? get userId => _identity.userId;
  String get currentSessionId => _session.getCurrentSessionId();

  /// SDK-7: Whether auto-captured events (screen_view, network_response,
  /// app_opened/backgrounded) should currently be enqueued. Manual
  /// `track(...)` calls are unaffected.
  bool get isDiscoveryActive => _isDiscoveryActive;

  /// SDK-7: Server-pushed deadline for the current discovery window, or null.
  DateTime? get discoveryEndsAt => _discoveryEndsAt;

  /// Boots subsystems. Must be awaited before any tracking call.
  Future<void> start() async {
    if (_started) return;
    try {
      _identity = await UserIdentity.load();
      _storage = await LocalEventStorage.load();
      _queue = EventQueue(
        batchSize: config.batchSize,
        maxQueueSize: config.maxQueueSize,
        hardCap: config.batchMaxEvents,
        onBatchReady: () {
          // Fire-and-forget; never await inside enqueue callback.
          unawaited(_safeFlush());
        },
        onDrop: config.debug
            ? (m) {
                // ignore: avoid_print
                print("[ProductPilot] $m");
              }
            : null,
      );
      _sender = EventSender(
        endpoint: config.endpoint,
        projectKey: projectKey,
        httpClient: httpClient,
        debug: config.debug,
      );
      _session = SessionManager(
        sessionTimeout: config.sessionTimeout,
        emit: _emitAuto,
        clock: now,
        uuid: _uuid,
      );
      _screen = ScreenTracker(emit: _emitAuto, clock: now);
      _errorTracker = ErrorTracker(emit: _emitAuto, clock: now);
      _lifecycle = ProductPilotLifecycleObserver(
        onLifecycleEvent: _emitAuto,
      );

      // Restore previously-failed events for retry.
      final pending = await _storage.load_();
      if (pending.isNotEmpty) {
        for (final ev in pending) {
          _queue.enqueue(ev);
        }
        await _storage.clear();
      }

      // Auto session_start.
      if (config.autoTrackSessions) {
        _session.startSession();
      }

      // Error hooks.
      if (config.autoTrackErrors) {
        try {
          _errorTracker.attach();
        } catch (_) {
          // ignore - in test environments PlatformDispatcher may be locked.
        }
      }

      // Lifecycle observer for session timeout & background flush.
      try {
        WidgetsBinding.instance.addObserver(this);
      } catch (_) {
        // ignore - in tests without binding.
      }

      // SDK-3: Attach the dedicated lifecycle observer that emits
      // app_opened / app_backgrounded auto events.
      _lifecycle.attach();

      _startFlushTimer();
      _started = true;
    } catch (e) {
      // SDK MUST NOT crash host app. Log only.
      if (config.debug) {
        // ignore: avoid_print
        print("[ProductPilot] init failed: $e");
      }
    }
  }

  void _startFlushTimer() {
    _flushTimer?.cancel();
    final interval = Duration(seconds: config.flushIntervalSeconds);
    _flushTimer = Timer.periodic(interval, (_) {
      unawaited(_safeFlush());
    });
  }

  Future<void> _safeFlush() async {
    if (_flushInProgress) return;
    _flushInProgress = true;
    try {
      await flush();
    } catch (_) {
      // swallow
    } finally {
      _flushInProgress = false;
    }
  }

  /// Public track. Sanitises PII and enqueues an event.
  Future<void> track(
    String eventName, {
    Map<String, dynamic>? properties,
  }) async {
    try {
      if (!_started) return;
      final safeProps = _piiGuard.sanitize(properties);
      final mergedProps = <String, dynamic>{
        if (_userProperties.isNotEmpty) ..._userProperties,
        if (safeProps != null) ...safeProps,
      };
      final event = ProductPilotEvent(
        eventId: _uuid.v4(),
        eventName: eventName,
        eventType: inferEventType(eventName),
        userId: _identity.userId,
        anonymousId: _identity.anonymousId,
        sessionId: _session.getCurrentSessionId(),
        timestamp: now(),
        platform: "flutter",
        appVersion: appName,
        device: _device.toJson(),
        properties: mergedProps.isEmpty ? null : mergedProps,
      );
      _queue.enqueue(event);
    } catch (e) {
      if (config.debug) {
        // ignore: avoid_print
        print("[ProductPilot] track failed: $e");
      }
    }
  }

  /// Auto-emit path (used by SessionManager, ScreenTracker, ErrorTracker,
  /// LifecycleObserver, DioInterceptor, GoRouterObserver).
  ///
  /// Auto events are NOT user-property merged or PII-filtered (they are
  /// generated by the SDK itself), but we still go through enqueue for
  /// batching.
  ///
  /// LLD §15.1: SDK must never crash the host app — a single try/catch
  /// swallows transient failures (e.g. queue not ready during boot) and
  /// logs them in debug mode.
  ///
  /// SDK-7: When the server has pushed `discoveryMode=false`, auto events
  /// are dropped here. Manual `track(...)` calls bypass this gate.
  void _emitAuto(String eventName, Map<String, dynamic> properties) {
    if (!_isDiscoveryActive) {
      if (config.debug) {
        // ignore: avoid_print
        print("[ProductPilot] discovery off; dropped auto event '$eventName'");
      }
      return;
    }
    try {
      final event = ProductPilotEvent(
        eventId: _uuid.v4(),
        eventName: eventName,
        eventType: inferEventType(eventName),
        userId: _identity.userId,
        anonymousId: _identity.anonymousId,
        sessionId: _session.getCurrentSessionId(),
        timestamp: now(),
        platform: "flutter",
        appVersion: appName,
        device: _device.toJson(),
        properties: properties,
      );
      _queue.enqueue(event);
      if (config.debug) {
        // ignore: avoid_print
        print("[ProductPilot] enqueued auto event '$eventName' "
            "(queue length=${_queue.length})");
      }
    } catch (e, st) {
      if (config.debug) {
        // ignore: avoid_print
        print("[ProductPilot] auto emit failed for '$eventName': $e\n$st");
      }
    }
  }

  /// Notify the screen tracker (called from NavigatorObserver and exposed
  /// via `ProductPilot.trackScreen`).
  void trackScreen(String screenName) {
    if (config.debug) {
      // ignore: avoid_print
      print("[ProductPilot] trackScreen('$screenName') "
          "started=$_started autoTrackScreens=${config.autoTrackScreens}");
    }
    if (!_started || !config.autoTrackScreens) return;
    try {
      _screen.onScreenEnter(screenName);
    } catch (e) {
      if (config.debug) {
        // ignore: avoid_print
        print("[ProductPilot] trackScreen failed: $e");
      }
    }
  }

  Future<void> identify(String userId, {Map<String, dynamic>? properties}) async {
    try {
      await _identity.setUserId(userId);
      if (properties != null) {
        _userProperties = {..._userProperties, ...properties};
      }
      await track("user_identified", properties: properties);
    } catch (_) {}
  }

  void setUserProperties(Map<String, dynamic> properties) {
    final safe = _piiGuard.sanitize(properties) ?? {};
    _userProperties = {..._userProperties, ...safe};
  }

  /// Drains queue and ships in batches. On failure, events are persisted.
  ///
  /// SDK-6: A drained batch is split into payload-size-bounded chunks
  /// (`config.maxPayloadBytes`) before being sent so we never push a
  /// payload the backend will reject.
  Future<void> flush() async {
    if (!_started) return;
    while (_queue.isNotEmpty) {
      final batch = _queue.drain(config.batchSize);
      if (batch.isEmpty) break;
      final chunks = _splitByPayloadSize(batch, config.maxPayloadBytes);
      bool failed = false;
      for (final chunk in chunks) {
        SendResult result;
        try {
          result = await _sender.send(chunk);
        } catch (e) {
          result = SendResult.failure(e.toString());
        }
        // SDK-7: Propagate discovery state from the ACK if present.
        if (result.discoveryMode != null || result.discoveryEndsAt != null) {
          applyDiscoveryState(
            discoveryMode: result.discoveryMode,
            discoveryEndsAt: result.discoveryEndsAt,
          );
        }
        if (!result.success) {
          try {
            await _storage.append(chunk);
          } catch (_) {}
          if (config.debug) {
            // ignore: avoid_print
            print("[ProductPilot] flush failed; persisted ${chunk.length} "
                "events: ${result.errorMessage}");
          }
          failed = true;
          break;
        }
      }
      if (failed) break;
    }
  }

  /// SDK-6: Greedy split. We never send a single event by itself unless its
  /// own JSON exceeds the cap (in which case we send it anyway — the server
  /// will reject it and we'll persist to local storage, which is the
  /// correct behaviour since we can't shrink an oversize event without
  /// losing data).
  List<List<ProductPilotEvent>> _splitByPayloadSize(
    List<ProductPilotEvent> events,
    int maxBytes,
  ) {
    final result = <List<ProductPilotEvent>>[];
    var current = <ProductPilotEvent>[];
    var currentBytes = 0;
    for (final ev in events) {
      final size = _encodedSize(ev);
      // +1 byte for the JSON array comma. Cheap upper-bound estimate.
      if (current.isNotEmpty && currentBytes + size + 1 > maxBytes) {
        result.add(current);
        current = <ProductPilotEvent>[];
        currentBytes = 0;
      }
      current.add(ev);
      currentBytes += size + 1;
    }
    if (current.isNotEmpty) result.add(current);
    return result;
  }

  int _encodedSize(ProductPilotEvent ev) {
    try {
      return jsonEncode(ev.toJson()).length;
    } catch (_) {
      // If a property is non-encodable, send it anyway and let the server
      // reject it. Return a conservative size so the chunker doesn't loop.
      return 1024;
    }
  }

  /// SDK-7: Called by [EventSender] after each batch ACK so the client can
  /// keep its discovery state in sync with the backend.
  void applyDiscoveryState({bool? discoveryMode, DateTime? discoveryEndsAt}) {
    if (discoveryMode != null) {
      _isDiscoveryActive = discoveryMode;
    }
    _discoveryEndsAt = discoveryEndsAt;
    if (config.debug) {
      // ignore: avoid_print
      print("[ProductPilot] discovery state -> active=$_isDiscoveryActive "
          "endsAt=$_discoveryEndsAt");
    }
  }

  Future<void> reset() async {
    try {
      await flush();
      await _identity.reset();
      _userProperties = {};
      _queue.clear();
      await _storage.clear();
    } catch (_) {}
  }

  Future<void> shutdown() async {
    try {
      _flushTimer?.cancel();
      _flushTimer = null;
      try {
        WidgetsBinding.instance.removeObserver(this);
      } catch (_) {}
      if (config.autoTrackErrors) {
        try {
          _errorTracker.detach();
        } catch (_) {}
      }
      try {
        _lifecycle.detach();
      } catch (_) {}
      await flush();
      _started = false;
    } catch (_) {}
  }

  // WidgetsBindingObserver -------------------------------------------------

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_started || !config.autoTrackSessions) return;
    try {
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.detached ||
          state == AppLifecycleState.hidden) {
        _session.onBackground();
        unawaited(_safeFlush());
      } else if (state == AppLifecycleState.resumed) {
        _session.onForeground();
      }
    } catch (_) {}
  }

  // Test helpers -----------------------------------------------------------

  @visibleForTesting
  EventQueue get debugQueue => _queue;

  @visibleForTesting
  EventSender get debugSender => _sender;

  @visibleForTesting
  SessionManager get debugSession => _session;

  @visibleForTesting
  ScreenTracker get debugScreen => _screen;

  @visibleForTesting
  ErrorTracker get debugErrorTracker => _errorTracker;

  @visibleForTesting
  LocalEventStorage get debugStorage => _storage;

  @visibleForTesting
  UserIdentity get debugIdentity => _identity;

  @visibleForTesting
  ProductPilotLifecycleObserver get debugLifecycle => _lifecycle;
}
