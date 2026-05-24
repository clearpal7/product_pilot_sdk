# Changelog

All notable changes to `product_pilot_sdk` are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [0.1.0] - 2026-05-24

First publishable release. Renamed from the internal `ai_insight_sdk` package
per the ProductPilot brand consolidation (LLD v0.2).

### Added
- `ProductPilot.init()` — one-call SDK initialisation with anonymous ID
  generation, session management, and batched event transport.
- `ProductPilot.track()` / `trackScreen()` / `identify()` / `reset()` /
  `flush()` public API.
- `ProductPilotNavigatorObserver` — drop-in `Navigator.observers` entry
  that emits `screen_view` events automatically.
- `ProductPilotLifecycleObserver` — wraps `WidgetsBindingObserver` to
  emit `app_opened` / `app_backgrounded`.
- `ProductPilotDioInterceptor` — captures `network_response` events
  from Dio with privacy-safe defaults (no body, no headers).
- `ProductPilotGoRouterObserver` — go_router compatible observer that
  tracks named routes via `state.fullPath` with `RouteSettings.name`
  fallback for cross-version compatibility.
- `schemaVersion: 1` on every outbound event (LLD §9.2 contract).
- Configurable batching: `batchMaxEvents` (100), `batchMaxAge` (10s),
  `maxPayloadBytes` (256 KB).
- Discovery Mode server-push receiver: parses `discoveryMode` +
  `discoveryEndsAt` from each batch ACK; `ProductPilot.isDiscoveryActive`
  static getter for host apps. When the backend signals
  `discoveryMode=false`, auto-captured events are suppressed and only
  explicit `track()` calls are emitted (LLD §21 contract).
- Local event storage + retry policy for offline / failed sends.
- PII guard utility (`PiiGuard`) for sanitising user properties.

### Migration from `ai_insight_sdk`
- Package: `ai_insight_sdk` → `product_pilot_sdk`
- Library: `package:ai_insight_sdk/ai_insight.dart` →
  `package:product_pilot_sdk/product_pilot.dart`
- Classes: `AiInsight*` → `ProductPilot*` (5 public symbols renamed;
  `UserIdentity` kept as brand-neutral).
- Transport contract unchanged — `POST /v1/events/batch` with
  `X-Project-Key` header.
