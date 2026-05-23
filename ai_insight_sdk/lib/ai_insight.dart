/// AI Insight Flutter SDK.
///
/// Public entry-point. See LLD §6.2 for the documented surface.
library ai_insight;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'src/config/ai_insight_config.dart';
import 'src/core/ai_insight_client.dart';

export 'src/config/ai_insight_config.dart';
export 'src/core/ai_insight_client.dart' show AiInsightClient;
export 'src/model/ai_event.dart' show AiEvent;
export 'src/model/user_identity.dart' show UserIdentity;
export 'src/observer/ai_insight_navigator_observer.dart';

class AiInsight {
  AiInsight._();

  static AiInsightClient? _instance;

  /// Test-only override.
  @visibleForTesting
  static set debugInstance(AiInsightClient? client) => _instance = client;

  @visibleForTesting
  static AiInsightClient? get debugInstance => _instance;

  /// Initialises the SDK. Safe to call once at app start (LLD §6.2).
  static Future<void> init({
    required String projectKey,
    String? appName,
    String environment = "production",
    AiInsightConfig? config,
    http.Client? httpClient,
  }) async {
    if (_instance != null) {
      // Re-init is a no-op for safety.
      return;
    }
    final client = AiInsightClient(
      projectKey: projectKey,
      appName: appName,
      environment: environment,
      config: config ?? const AiInsightConfig(),
      httpClient: httpClient,
    );
    await client.start();
    _instance = client;
  }

  static Future<void> track(
    String eventName, {
    Map<String, dynamic>? properties,
  }) async {
    final c = _instance;
    if (c == null) return;
    await c.track(eventName, properties: properties);
  }

  /// Internal route used by the NavigatorObserver.
  static Future<void> trackScreen(String screenName) async {
    final c = _instance;
    if (c == null) return;
    c.trackScreen(screenName);
  }

  static Future<void> identify({
    required String userId,
    Map<String, dynamic>? properties,
  }) async {
    final c = _instance;
    if (c == null) return;
    await c.identify(userId, properties: properties);
  }

  static Future<void> setUserProperties(Map<String, dynamic> properties) async {
    final c = _instance;
    if (c == null) return;
    c.setUserProperties(properties);
  }

  static Future<void> flush() async {
    final c = _instance;
    if (c == null) return;
    await c.flush();
  }

  static Future<void> reset() async {
    final c = _instance;
    if (c == null) return;
    await c.reset();
  }

  /// Tears down the SDK. Useful in tests; in production, the SDK lives the
  /// lifetime of the app.
  static Future<void> shutdown() async {
    final c = _instance;
    _instance = null;
    if (c == null) return;
    await c.shutdown();
  }
}
