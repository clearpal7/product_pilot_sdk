import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:product_pilot_sdk/src/observer/product_pilot_dio_interceptor.dart';

// SDK-4 (LLD §6.4):
// ProductPilotDioInterceptor emits one event per Dio request, defaults to
// NO body/headers, and exposes durationMs + screenName.
void main() {
  test('successful Dio request emits exactly one network_response event',
      () async {
    final events = <Map<String, dynamic>>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'));
    dio.httpClientAdapter = _FakeAdapter((req) => ResponseBody.fromString(
          '{"ok":true}',
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        ));

    int clock = 0;
    dio.interceptors.add(ProductPilotDioInterceptor(
      onNetworkEvent: events.add,
      now: () => clock += 25, // each tick = 25ms
    ));

    final resp = await dio.get('/things');
    expect(resp.statusCode, equals(200));
    expect(events, hasLength(1));
    final ev = events.single;
    expect(ev['type'], equals('network_response'));
    expect(ev['method'], equals('GET'));
    expect(ev['path'], equals('/things'));
    expect(ev['statusCode'], equals(200));
    expect(ev['durationMs'], greaterThan(0));
  });

  test('failing Dio request emits one network_error event', () async {
    final events = <Map<String, dynamic>>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'));
    dio.httpClientAdapter = _FakeAdapter((req) => ResponseBody.fromString(
          'bad',
          500,
          headers: {
            Headers.contentTypeHeader: ['text/plain'],
          },
        ));

    dio.interceptors.add(ProductPilotDioInterceptor(
      onNetworkEvent: events.add,
    ));

    try {
      await dio.get('/boom');
      fail('expected DioException');
    } on DioException {
      // expected
    }

    expect(events, hasLength(1));
    final ev = events.single;
    expect(ev['type'], equals('network_error'));
    expect(ev['method'], equals('GET'));
    expect(ev['path'], equals('/boom'));
    expect(ev['statusCode'], equals(500));
  });

  test('no request body/headers leak when captureBody/captureHeaders are false',
      () async {
    final events = <Map<String, dynamic>>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'));
    dio.httpClientAdapter = _FakeAdapter((req) => ResponseBody.fromString(
          '{}',
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        ));

    dio.interceptors.add(ProductPilotDioInterceptor(
      onNetworkEvent: events.add,
    ));

    await dio.post('/login', data: {'password': 'secret'},
        options: Options(headers: {'Authorization': 'Bearer s3cret'}));

    expect(events, hasLength(1));
    final ev = events.single;
    expect(ev.containsKey('body'), isFalse);
    expect(ev.containsKey('headers'), isFalse);
  });

  test('screenNameProvider callback is invoked for each emitted event',
      () async {
    final events = <Map<String, dynamic>>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'));
    dio.httpClientAdapter = _FakeAdapter((req) => ResponseBody.fromString(
          '{}',
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        ));

    int calls = 0;
    dio.interceptors.add(ProductPilotDioInterceptor(
      onNetworkEvent: events.add,
      screenNameProvider: () {
        calls++;
        return 'CheckoutPage';
      },
    ));

    await dio.get('/cart');
    expect(events, hasLength(1));
    expect(events.single['screenName'], equals('CheckoutPage'));
    expect(calls, equals(1));
  });

  test('durationMs is approximately the response time (>0)', () async {
    final events = <Map<String, dynamic>>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'));
    dio.httpClientAdapter = _FakeAdapter((req) async {
      // Simulate latency.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return ResponseBody.fromString(
        '{}',
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    });

    dio.interceptors.add(ProductPilotDioInterceptor(
      onNetworkEvent: events.add,
    ));

    await dio.get('/slow');
    expect(events, hasLength(1));
    final d = events.single['durationMs'] as int;
    expect(d, greaterThan(0));
  });

  test('captureBody=true includes body when set explicitly', () async {
    final events = <Map<String, dynamic>>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'));
    dio.httpClientAdapter = _FakeAdapter((req) => ResponseBody.fromString(
          '{}',
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        ));

    dio.interceptors.add(ProductPilotDioInterceptor(
      captureBody: true,
      onNetworkEvent: events.add,
    ));

    await dio.post('/x', data: {'hello': 'world'});
    expect(events.single.containsKey('body'), isTrue);
  });
}

/// Lightweight Dio adapter that returns whatever the callback produces,
/// without any real HTTP. Supports both sync ResponseBody and Futures.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);
  final FutureOr<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<dynamic>? cancelFuture,
  ) async {
    final result = handler(options);
    if (result is Future<ResponseBody>) return result;
    return result;
  }
}
