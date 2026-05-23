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

  /// SDK-6 (LLD §6.1 / §24.3): Hard cap on events per batch. When the queue
  /// length reaches this number, an immediate flush is triggered.
  final int batchMaxEvents;

  /// SDK-6 (LLD §6.1 / §24.3): Maximum age before a partial batch is
  /// flushed even if it has not reached `batchMaxEvents`.
  final Duration batchMaxAge;

  /// SDK-6 (LLD §6.1 / §24.3): Conservative SDK-side cap on serialized
  /// payload size. The server enforces 512KB; the SDK splits batches that
  /// would exceed 256KB to keep well below the limit.
  final int maxPayloadBytes;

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
    this.batchMaxEvents = 100,
    this.batchMaxAge = const Duration(seconds: 10),
    this.maxPayloadBytes = 256 * 1024,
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
    int? batchMaxEvents,
    Duration? batchMaxAge,
    int? maxPayloadBytes,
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
      batchMaxEvents: batchMaxEvents ?? this.batchMaxEvents,
      batchMaxAge: batchMaxAge ?? this.batchMaxAge,
      maxPayloadBytes: maxPayloadBytes ?? this.maxPayloadBytes,
    );
  }
}
