import 'package:flutter/material.dart';
import 'package:product_pilot_sdk/product_pilot.dart';

// Smoke-test app. Run with:
//   flutter run -d <device> \
//     --dart-define=PRODUCT_PILOT_ENDPOINT=http://localhost:8080
//
// Not part of CI verification - human only.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ProductPilot.init(
    projectKey: "pk_live_example",
    appName: "product_pilot_example",
    environment: "development",
    config: const ProductPilotConfig(
      endpoint: String.fromEnvironment(
        "PRODUCT_PILOT_ENDPOINT",
        defaultValue: "http://localhost:8080",
      ),
      debug: true,
      batchSize: 5,
      flushIntervalSeconds: 10,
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

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Home")),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton(
              onPressed: () {
                ProductPilot.track(
                  "test_event",
                  properties: {"source": "home_button"},
                );
              },
              child: const Text("Track test_event"),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pushNamed("/detail");
              },
              child: const Text("Open Detail"),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                ProductPilot.identify(
                  userId: "user_123",
                  properties: {"plan": "pro"},
                );
              },
              child: const Text("Identify user_123"),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                ProductPilot.flush();
              },
              child: const Text("Flush"),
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
