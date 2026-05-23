// SDK-001: ProductPilotConfig per LLD §6.3
//
// Holds all tunable parameters for the SDK. All defaults match the LLD spec.
class ProductPilotConfig {
  /// Backend endpoint base URL. The SDK appends `/v1/events/batch` for sending.
  final String endpoint;

  /// Periodic flush interval in seconds.
  final int flushIntervalSeconds;

  /// Number of events that triggers an immediate flush.
  final int batchSize;

  /// Maximum number of events allowed in memory before old events are dropped.
  final int maxQueueSize;

  /// Whether `ProductPilotNavigatorObserver` should emit screen events.
  final bool autoTrackScreens;

  /// Whether `SessionManager` should emit session_start / session_end events.
  final bool autoTrackSessions;

  /// Whether `ErrorTracker` should emit error_occurred events.
  final bool autoTrackErrors;

  /// Enables verbose logging for development.
  final bool debug;

  /// Duration of inactivity after which a new session is started.
  final Duration sessionTimeout;

  const ProductPilotConfig({
    this.endpoint = "https://api.example.com",
    this.flushIntervalSeconds = 30,
    this.batchSize = 20,
    this.maxQueueSize = 1000,
    this.autoTrackScreens = true,
    this.autoTrackSessions = true,
    this.autoTrackErrors = true,
    this.debug = false,
    this.sessionTimeout = const Duration(minutes: 30),
  });

  ProductPilotConfig copyWith({
    String? endpoint,
    int? flushIntervalSeconds,
    int? batchSize,
    int? maxQueueSize,
    bool? autoTrackScreens,
    bool? autoTrackSessions,
    bool? autoTrackErrors,
    bool? debug,
    Duration? sessionTimeout,
  }) {
    return ProductPilotConfig(
      endpoint: endpoint ?? this.endpoint,
      flushIntervalSeconds: flushIntervalSeconds ?? this.flushIntervalSeconds,
      batchSize: batchSize ?? this.batchSize,
      maxQueueSize: maxQueueSize ?? this.maxQueueSize,
      autoTrackScreens: autoTrackScreens ?? this.autoTrackScreens,
      autoTrackSessions: autoTrackSessions ?? this.autoTrackSessions,
      autoTrackErrors: autoTrackErrors ?? this.autoTrackErrors,
      debug: debug ?? this.debug,
      sessionTimeout: sessionTimeout ?? this.sessionTimeout,
    );
  }
}
