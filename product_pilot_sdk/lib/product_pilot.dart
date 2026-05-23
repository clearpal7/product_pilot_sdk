/// Product Pilot Flutter SDK.
///
/// Public entry-point. See LLD §6.2 for the documented surface.
library product_pilot;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'src/config/product_pilot_config.dart';
import 'src/core/product_pilot_client.dart';

export 'src/config/product_pilot_config.dart';
export 'src/core/product_pilot_client.dart' show ProductPilotClient;
export 'src/model/product_pilot_event.dart' show ProductPilotEvent;
export 'src/model/user_identity.dart' show UserIdentity;
export 'src/observer/product_pilot_navigator_observer.dart';
export 'src/observer/product_pilot_lifecycle_observer.dart';
export 'src/observer/product_pilot_dio_interceptor.dart';
export 'src/observer/product_pilot_go_router_observer.dart';

class ProductPilot {
  ProductPilot._();

  static ProductPilotClient? _instance;

  /// Test-only override.
  @visibleForTesting
  static set debugInstance(ProductPilotClient? client) => _instance = client;

  @visibleForTesting
  static ProductPilotClient? get debugInstance => _instance;

  /// Initialises the SDK. Safe to call once at app start (LLD §6.2).
  static Future<void> init({
    required String projectKey,
    String? appName,
    String environment = "production",
    ProductPilotConfig? config,
    http.Client? httpClient,
  }) async {
    if (_instance != null) {
      // Re-init is a no-op for safety.
      return;
    }
    final client = ProductPilotClient(
      projectKey: projectKey,
      appName: appName,
      environment: environment,
      config: config ?? const ProductPilotConfig(),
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
  /// SDK-7: read-only flag for host apps that want to display the state.
  /// Defaults to true when the SDK is uninitialised.
  static bool get isDiscoveryActive => _instance?.isDiscoveryActive ?? true;

  /// SDK-7: optional deadline for the active discovery window, or null.
  static DateTime? get discoveryEndsAt => _instance?.discoveryEndsAt;

  static Future<void> shutdown() async {
    final c = _instance;
    _instance = null;
    if (c == null) return;
    await c.shutdown();
  }
}
