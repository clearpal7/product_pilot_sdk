import 'package:dio/dio.dart';

// SDK-4: ProductPilotDioInterceptor per LLD §6.4
//
// Captures `network_response` / `network_error` events for outbound Dio
// requests. Privacy defaults are conservative:
//   * captureBody=false
//   * captureHeaders=false
// Hosts that explicitly opt-in via the constructor accept the risk of
// leaking auth tokens / cookies; a debug warning is emitted when they do.
class ProductPilotDioInterceptor extends Interceptor {
  ProductPilotDioInterceptor({
    this.captureBody = false,
    this.captureHeaders = false,
    required this.onNetworkEvent,
    this.screenNameProvider,
    this.now,
  }) {
    if (captureBody) {
      // ignore: avoid_print
      print("[ProductPilot] WARNING: Dio interceptor captureBody=true. "
          "Request/response bodies may contain PII or secrets.");
    }
    if (captureHeaders) {
      // ignore: avoid_print
      print("[ProductPilot] WARNING: Dio interceptor captureHeaders=true. "
          "Headers may contain auth tokens or cookies.");
    }
  }

  final bool captureBody;
  final bool captureHeaders;
  final void Function(Map<String, dynamic> event) onNetworkEvent;
  final String Function()? screenNameProvider;

  /// Injectable clock for deterministic tests. Defaults to wall-clock.
  final int Function()? now;

  /// Map of request-options hashcode -> request-start epoch ms. The
  /// interceptor's lifetime is the host app, but we still defensively cap
  /// the map size to avoid leaks if onResponse is somehow never called.
  static const int _maxInflight = 1024;
  final Map<int, int> _startTimes = <int, int>{};

  int _epochMs() => now?.call() ?? DateTime.now().millisecondsSinceEpoch;

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    if (_startTimes.length >= _maxInflight) {
      // Drop the oldest record to keep the map bounded.
      _startTimes.remove(_startTimes.keys.first);
    }
    _startTimes[options.hashCode] = _epochMs();
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _emit(
      'network_response',
      response.requestOptions,
      statusCode: response.statusCode,
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _emit(
      'network_error',
      err.requestOptions,
      statusCode: err.response?.statusCode,
    );
    handler.next(err);
  }

  void _emit(
    String type,
    RequestOptions options, {
    int? statusCode,
  }) {
    final start = _startTimes.remove(options.hashCode) ?? _epochMs();
    final duration = _epochMs() - start;
    final event = <String, dynamic>{
      'type': type,
      'method': options.method,
      'path': options.path, // server-side sanitization happens later
      'statusCode': statusCode,
      'durationMs': duration,
      'screenName': screenNameProvider?.call(),
    };
    if (captureBody && options.data != null) {
      event['body'] = options.data.toString();
    }
    if (captureHeaders) {
      event['headers'] = Map<String, dynamic>.from(options.headers);
    }
    onNetworkEvent(event);
  }
}
