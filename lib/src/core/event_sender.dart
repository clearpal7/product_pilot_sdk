import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../model/product_pilot_event.dart';
import 'retry_policy.dart';

// SDK-006: EventSender per LLD §6.10
//
// Posts a batch to `$endpoint/v1/events/batch` with the required headers and
// retries on 5xx / 429 / network error. 4xx (except 429) is non-retryable.
class SendResult {
  final int accepted;
  final int duplicated;
  final int rejected;
  final bool success;
  final String? errorMessage;

  /// SDK-7 (LLD §21): Server-pushed discovery flag. `null` means the server
  /// did not include this field in the ACK (treat as "no change").
  final bool? discoveryMode;

  /// SDK-7 (LLD §21): Optional deadline for the active discovery window.
  final DateTime? discoveryEndsAt;

  const SendResult({
    required this.accepted,
    required this.duplicated,
    required this.rejected,
    required this.success,
    this.errorMessage,
    this.discoveryMode,
    this.discoveryEndsAt,
  });

  factory SendResult.success({
    required int accepted,
    required int duplicated,
    required int rejected,
    bool? discoveryMode,
    DateTime? discoveryEndsAt,
  }) =>
      SendResult(
        accepted: accepted,
        duplicated: duplicated,
        rejected: rejected,
        success: true,
        discoveryMode: discoveryMode,
        discoveryEndsAt: discoveryEndsAt,
      );

  factory SendResult.failure(String reason) => SendResult(
        accepted: 0,
        duplicated: 0,
        rejected: 0,
        success: false,
        errorMessage: reason,
      );

  @override
  String toString() =>
      "SendResult(success=$success, accepted=$accepted, duplicated=$duplicated, "
      "rejected=$rejected, discoveryMode=$discoveryMode, "
      "discoveryEndsAt=$discoveryEndsAt, error=$errorMessage)";
}

class EventSender {
  static const String kSdkName = "product-pilot-flutter";
  static const String kSdkVersion = "0.1.0";

  final String endpoint;
  final String projectKey;
  final http.Client httpClient;
  final RetryPolicy retryPolicy;
  final bool debug;

  EventSender({
    required this.endpoint,
    required this.projectKey,
    required this.httpClient,
    RetryPolicy? retryPolicy,
    this.debug = false,
  }) : retryPolicy = retryPolicy ?? const RetryPolicy();

  Uri get _url => Uri.parse("$endpoint/v1/events/batch");

  Map<String, String> get _headers => {
        "Content-Type": "application/json",
        "X-Project-Key": projectKey,
        "X-SDK-Name": kSdkName,
        "X-SDK-Version": kSdkVersion,
      };

  /// Sends a batch. Returns a SendResult (never throws).
  Future<SendResult> send(List<ProductPilotEvent> events) async {
    if (events.isEmpty) {
      return SendResult.success(accepted: 0, duplicated: 0, rejected: 0);
    }
    final body = jsonEncode({
      "events": events.map((e) => e.toJson()).toList(),
    });

    try {
      return await retryPolicy.run<SendResult>((attempt) async {
        if (debug) {
          // ignore: avoid_print
          print("[ProductPilot] sending ${events.length} events (attempt $attempt)");
        }
        late http.Response resp;
        try {
          resp = await httpClient.post(_url, headers: _headers, body: body);
        } catch (e) {
          // Network-level error -> retryable
          throw Exception("network: $e");
        }
        final code = resp.statusCode;
        if (code >= 200 && code < 300) {
          try {
            final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
            // SDK-7: read discoveryMode + discoveryEndsAt from ACK.
            final discoveryMode = decoded["discoveryMode"] is bool
                ? decoded["discoveryMode"] as bool
                : null;
            DateTime? discoveryEndsAt;
            final endsAtRaw = decoded["discoveryEndsAt"];
            if (endsAtRaw is String && endsAtRaw.isNotEmpty) {
              discoveryEndsAt = DateTime.tryParse(endsAtRaw);
            }
            return SendResult.success(
              accepted: (decoded["accepted"] ?? events.length) as int,
              duplicated: (decoded["duplicated"] ?? 0) as int,
              rejected: (decoded["rejected"] ?? 0) as int,
              discoveryMode: discoveryMode,
              discoveryEndsAt: discoveryEndsAt,
            );
          } catch (_) {
            return SendResult.success(
              accepted: events.length,
              duplicated: 0,
              rejected: 0,
            );
          }
        }
        if (code == 429 || code >= 500) {
          throw Exception("retryable http $code: ${_trim(resp.body)}");
        }
        // 4xx other than 429: non-retryable.
        throw NonRetryableError(
          "http $code: ${_trim(resp.body)}",
          statusCode: code,
        );
      });
    } on NonRetryableError catch (e) {
      return SendResult.failure(e.toString());
    } catch (e) {
      return SendResult.failure(e.toString());
    }
  }

  static String _trim(String s) =>
      s.length > 200 ? "${s.substring(0, 200)}..." : s;
}
