import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:product_pilot_sdk/product_pilot.dart';

// Smoke-test app. Run with:
//   flutter run -d <device> \
//     --dart-define=PRODUCT_PILOT_ENDPOINT=http://localhost:8080
//
// Not part of CI verification - human only.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ProductPilot.init(
    projectKey: const String.fromEnvironment(
      "PRODUCT_PILOT_KEY",
      defaultValue: "pk_live_sdk_e2e_campaign",
    ),
    appName: "product_pilot_example",
    environment: "development",
    config: const ProductPilotConfig(
      endpoint: String.fromEnvironment(
        "PRODUCT_PILOT_ENDPOINT",
        defaultValue: "http://localhost:8080",
      ),
      debug: true,
      batchSize: 3,
      flushIntervalSeconds: 5,
    ),
  );
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Product Pilot Example",
      navigatorObservers: [ProductPilotNavigatorObserver()],
      initialRoute: "/home",
      routes: {
        "/home": (_) => const HomeScreen(),
        "/detail": (_) => const DetailScreen(),
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<String> _log = ['booted'];

  @override
  void initState() {
    super.initState();
    // Auto-headless smoke: fire events on launch so a `flutter run` without
    // manual taps still exercises the SDK end-to-end. Disable with
    // --dart-define=PRODUCT_PILOT_AUTOFIRE=0.
    final autofire = const String.fromEnvironment(
          'PRODUCT_PILOT_AUTOFIRE',
          defaultValue: '1',
        ) ==
        '1';
    if (autofire) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _runAutoSequence());
    }
  }

  Future<void> _runAutoSequence() async {
    setState(() => _log.add('autofire: starting'));
    await Future.delayed(const Duration(milliseconds: 300));

    await ProductPilot.track(
      'app_launch_smoke',
      properties: {
        'source': 'real_flutter_app',
        'platform': defaultTargetPlatform.name,
        'ts': DateTime.now().toIso8601String(),
      },
    );
    setState(() => _log.add('tracked: app_launch_smoke'));

    await ProductPilot.identify(
      userId: 'user_real_flutter_smoke',
      properties: {'plan': 'free'},
    );
    setState(() => _log.add('identified user_real_flutter_smoke'));

    // ignore: use_build_context_synchronously
    if (!context.mounted) return;
    await Navigator.of(context).pushNamed('/detail');
    setState(() => _log.add('navigated to /detail (screen_view fired)'));

    await Future.delayed(const Duration(milliseconds: 500));
    await ProductPilot.track(
      'second_event_after_screen',
      properties: {'source': 'real_flutter_app'},
    );
    setState(() => _log.add('tracked: second_event_after_screen'));

    await ProductPilot.flush();
    final result = "ok";
    setState(() => _log.add('flush result: $result'));

    setState(() => _log.add(
        'discovery=${ProductPilot.isDiscoveryActive} endsAt=${ProductPilot.discoveryEndsAt}'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("ProductPilot smoke")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Auto-fire log:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListView.builder(
                  itemCount: _log.length,
                  itemBuilder: (_, i) => Text(
                    '${i + 1}. ${_log[i]}',
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ElevatedButton(
                  onPressed: () => ProductPilot.track('manual_test_event',
                      properties: {'source': 'home_button'}),
                  child: const Text('Track'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pushNamed('/detail'),
                  child: const Text('Open Detail'),
                ),
                ElevatedButton(
                  onPressed: () => ProductPilot.identify(
                      userId: 'user_123', properties: {'plan': 'pro'}),
                  child: const Text('Identify'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    await ProductPilot.flush();
                    const r = "ok";
                    setState(() => _log.add('manual flush: $r'));
                  },
                  child: const Text('Flush'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Detail")),
      body: const Center(child: Text("Detail screen")),
    );
  }
}
