# product_pilot_sdk

Flutter SDK for **ProductPilot** — product analytics with AI-driven event
recommendations.

ProductPilot collects raw screen views, navigation, network responses, and
lifecycle events, then proposes canonical product events (signup_completed,
payment_completed, …) and flags user-experience problems (high error rates,
abandoned flows) on the dashboard. No source code is ever uploaded.

## Installation

```yaml
dependencies:
  product_pilot_sdk: ^0.1.0
```

```bash
flutter pub get
```

## Quick start

```dart
import 'package:flutter/widgets.dart';
import 'package:product_pilot_sdk/product_pilot.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await ProductPilot.init(
    projectKey: 'pk_live_xxx',                  // from the dashboard
    appName: 'my_app',
    environment: 'production',
    config: const ProductPilotConfig(
      endpoint: 'https://api.productpilot.dev', // your backend
    ),
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorObservers: [ProductPilotNavigatorObserver()],
      home: const HomeScreen(),
    );
  }
}
```

## Manual events

```dart
await ProductPilot.track('add_to_cart', properties: {'sku': 'ABC-123'});
await ProductPilot.identify(userId: 'user_42', properties: {'plan': 'pro'});
await ProductPilot.flush();
```

## Auto-instrumentation

| Source | Class | What it captures |
|---|---|---|
| `Navigator` | `ProductPilotNavigatorObserver()` | `screen_view` on every push/replace |
| `go_router` | `ProductPilotGoRouterObserver()` | `screen_view` with `state.fullPath` |
| `Dio` | `ProductPilotDioInterceptor()` | `network_response` / `network_error` (path + method + status + duration). **Body and headers are NOT captured by default.** |
| App lifecycle | wired automatically | `app_opened` / `app_backgrounded` |

### Dio example

```dart
final dio = Dio()..interceptors.add(ProductPilotDioInterceptor());
```

### go_router example

```dart
final router = GoRouter(
  observers: [ProductPilotGoRouterObserver()],
  routes: [...],
);
```

## Discovery Mode

ProductPilot ships with `discoveryMode: true` so the SDK auto-collects every
navigation and network call. The backend signals the SDK to stop auto-collection
24 hours after the first event is approved on the dashboard. After that
`ProductPilot.track()` keeps working but auto sources go quiet.

You can inspect the current state:

```dart
final active = ProductPilot.isDiscoveryActive;        // bool
final endsAt = ProductPilot.discoveryEndsAt;          // DateTime?
```

## Privacy

By design, the SDK never sends:
- Request bodies / response bodies
- HTTP headers (Authorization, Cookie, …)
- Source code
- Email / phone / payment tokens

Path parameters are masked server-side (`/users/12345/profile` → `/users/:id/profile`).

## Configuration

```dart
ProductPilotConfig(
  endpoint: 'https://api.productpilot.dev',
  debug: false,                  // verbose SDK logging
  batchMaxEvents: 100,           // events per network call
  batchMaxAge: Duration(seconds: 10),
  maxPayloadBytes: 256 * 1024,   // 256 KB
)
```

## Example app

A runnable example is in [`example/`](example/). Boot it with:

```bash
cd example
flutter run --dart-define=PRODUCT_PILOT_KEY=pk_live_xxx \
            --dart-define=PRODUCT_PILOT_ENDPOINT=http://localhost:8080
```

## License

MIT — see [LICENSE](LICENSE).
