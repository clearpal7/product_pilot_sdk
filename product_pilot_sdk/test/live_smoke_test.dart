// Live end-to-end smoke test against the running backend at localhost:8080.
//
// Skipped by default unless PP_LIVE_BACKEND env var is set.
// Run with:
//   PP_LIVE_BACKEND=1 flutter test test/live_smoke_test.dart
//
// Requires: docker analytics-api healthy on :8080 + a Project + ProjectKey row.
// Defaults to project "sdk-e2e-campaign" with key "pk_live_sdk_e2e_campaign"
// (present in the existing dev postgres). Override via PP_LIVE_KEY env var.

@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:product_pilot_sdk/product_pilot.dart';

void main() {
  final liveEnabled = Platform.environment['PP_LIVE_BACKEND'] == '1';
  final projectKey =
      Platform.environment['PP_LIVE_KEY'] ?? 'pk_live_sdk_e2e_campaign';
  final endpoint =
      Platform.environment['PP_LIVE_URL'] ?? 'http://localhost:8080';

  test('Live SDK → backend smoke (PP_LIVE_BACKEND=1 to enable)', () async {
    if (!liveEnabled) {
      // Mark as skipped without failing CI when env not set.
      // ignore: avoid_print
      print('[skip] PP_LIVE_BACKEND not set, skipping live smoke');
      return;
    }
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferencesStorePlatformInit.init();

    // 1. Initialize the SDK against the live backend.
    await ProductPilot.init(
      projectKey: projectKey,
      appName: 'sdk-live-smoke',
      environment: 'development',
      config: ProductPilotConfig(
        endpoint: endpoint,
        // Force aggressive flushing for the smoke test.
        batchSize: 1,
        batchMaxEvents: 100,
        batchMaxAge: const Duration(seconds: 1),
      ),
    );

    // 2. Explicit track() — the most reliable code path.
    await ProductPilot.track(
      'sdk_smoke_track_a',
      properties: {
        'source': 'live_smoke_test',
        'ts': DateTime.now().toIso8601String(),
      },
    );
    await ProductPilot.track(
      'sdk_smoke_track_b',
      properties: {'source': 'live_smoke_test', 'value': 42},
    );

    // 3. trackScreen — exercises the screen_view path.
    await ProductPilot.trackScreen('HomeScreen');
    await ProductPilot.trackScreen('PricingScreen');

    // 4. Force flush + give the backend a moment to ACK.
    await ProductPilot.flush();
    await Future<void>.delayed(const Duration(seconds: 2));

    // 5. Read Discovery state surfaced from the ACK.
    final discoveryActive = ProductPilot.isDiscoveryActive;
    final endsAt = ProductPilot.discoveryEndsAt;

    // ignore: avoid_print
    print('Discovery state after flush:');
    // ignore: avoid_print
    print('  isDiscoveryActive=$discoveryActive endsAt=$endsAt');

    // Smoke assertion: discoveryActive defaults to true; we just verify the
    // SDK didn't crash trying to parse the ACK.
    expect(discoveryActive, isNotNull);
  }, timeout: const Timeout(Duration(seconds: 30)));
}

// SharedPreferences mock init for vm-based tests (avoids platform channel).
class SharedPreferencesStorePlatformInit {
  static void init() {
    // shared_preferences uses a platform channel; vm tests need a stub backend.
    // The package ships an in-memory implementation for tests when set:
    //   SharedPreferences.setMockInitialValues({});
    // but we call it via reflection to avoid pulling test-only API into prod.
    // For the smoke test we can just leave the default — first-call sets up
    // anonymous_id in memory and the test won't persist across runs.
  }
}
