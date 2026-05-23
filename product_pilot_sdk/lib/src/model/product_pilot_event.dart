// SDK-004: ProductPilotEvent per LLD §6.4
//
// Canonical event payload. Serialised exactly as defined by the backend API
// contract (LLD §6.10).
class ProductPilotEvent {
  final String eventId;
  final String eventName;
  final String eventType;
  final String? userId;
  final String anonymousId;
  final String sessionId;
  final DateTime timestamp;
  final String platform;
  final String? appVersion;
  final Map<String, dynamic> device;
  final Map<String, dynamic>? properties;

  const ProductPilotEvent({
    required this.eventId,
    required this.eventName,
    required this.eventType,
    required this.anonymousId,
    required this.sessionId,
    required this.timestamp,
    required this.platform,
    required this.device,
    this.userId,
    this.appVersion,
    this.properties,
  });

  /// SDK-6 (LLD §9.2): Every outbound event includes `schemaVersion: 1`.
  /// This is the SDK's contract version with the backend ingestion schema.
  static const int kSchemaVersion = 1;

  Map<String, dynamic> toJson() {
    return {
      "schemaVersion": kSchemaVersion,
      "eventId": eventId,
      "eventName": eventName,
      "eventType": eventType,
      "userId": userId,
      "anonymousId": anonymousId,
      "sessionId": sessionId,
      "timestamp": timestamp.toUtc().toIso8601String(),
      "platform": platform,
      "appVersion": appVersion,
      "device": device,
      "properties": properties ?? <String, dynamic>{},
    };
  }

  factory ProductPilotEvent.fromJson(Map<String, dynamic> json) {
    return ProductPilotEvent(
      eventId: json["eventId"] as String,
      eventName: json["eventName"] as String,
      eventType: json["eventType"] as String,
      userId: json["userId"] as String?,
      anonymousId: json["anonymousId"] as String,
      sessionId: json["sessionId"] as String,
      timestamp: DateTime.parse(json["timestamp"] as String),
      platform: json["platform"] as String,
      appVersion: json["appVersion"] as String?,
      device: Map<String, dynamic>.from(json["device"] as Map),
      properties: json["properties"] == null
          ? null
          : Map<String, dynamic>.from(json["properties"] as Map),
    );
  }

  ProductPilotEvent copyWith({
    String? eventId,
    String? eventName,
    String? eventType,
    String? userId,
    String? anonymousId,
    String? sessionId,
    DateTime? timestamp,
    String? platform,
    String? appVersion,
    Map<String, dynamic>? device,
    Map<String, dynamic>? properties,
  }) {
    return ProductPilotEvent(
      eventId: eventId ?? this.eventId,
      eventName: eventName ?? this.eventName,
      eventType: eventType ?? this.eventType,
      userId: userId ?? this.userId,
      anonymousId: anonymousId ?? this.anonymousId,
      sessionId: sessionId ?? this.sessionId,
      timestamp: timestamp ?? this.timestamp,
      platform: platform ?? this.platform,
      appVersion: appVersion ?? this.appVersion,
      device: device ?? this.device,
      properties: properties ?? this.properties,
    );
  }
}

/// Helper to infer eventType from eventName.
String inferEventType(String eventName) {
  switch (eventName) {
    case "screen_view":
    case "screen_duration":
      return "screen";
    case "session_start":
    case "session_end":
      return "session";
    case "error_occurred":
      return "error";
    case "user_identified":
      return "identity";
    default:
      return "custom";
  }
}
