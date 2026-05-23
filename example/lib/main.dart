import 'package:flutter/material.dart';
import 'package:ai_insight_sdk/ai_insight.dart';

// Smoke-test app. Run with:
//   flutter run -d <device> \
//     --dart-define=AI_INSIGHT_ENDPOINT=http://localhost:8080
//
// Not part of CI verification - human only.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AiInsight.init(
    projectKey: "pk_live_example",
    appName: "ai_insight_example",
    environment: "development",
    config: const AiInsightConfig(
      endpoint: String.fromEnvironment(
        "AI_INSIGHT_ENDPOINT",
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
      title: "AI Insight Example",
      navigatorObservers: [AiInsightNavigatorObserver()],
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
                AiInsight.track(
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
                AiInsight.identify(
                  userId: "user_123",
                  properties: {"plan": "pro"},
                );
              },
              child: const Text("Identify user_123"),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                AiInsight.flush();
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
