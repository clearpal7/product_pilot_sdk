import 'dart:async';
import 'dart:math' as math;

// SDK-007: RetryPolicy per LLD §6.11
//
// Attempts an async operation up to `maxAttempts` times with exponential
// backoff (1s, 2s, 4s, capped at `maxBackoff`).
//
// `shouldRetry` decides retryability based on the thrown error or returned
// result. By default any thrown exception is retried; the caller may pass a
// `RetryableException` to mark non-retryable failures.
class RetryPolicy {
  final int maxAttempts;
  final Duration initialBackoff;
  final double multiplier;
  final Duration maxBackoff;

  /// Optional sleep override for tests.
  final Future<void> Function(Duration)? sleep;

  const RetryPolicy({
    this.maxAttempts = 3,
    this.initialBackoff = const Duration(seconds: 1),
    this.multiplier = 2.0,
    this.maxBackoff = const Duration(seconds: 10),
    this.sleep,
  });

  /// Runs `action`. If it throws `NonRetryableError`, the error is rethrown
  /// immediately. Otherwise retries with exponential backoff up to
  /// `maxAttempts`. On final failure, rethrows the last error.
  Future<T> run<T>(Future<T> Function(int attempt) action) async {
    Object? lastError;
    StackTrace? lastStack;
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        return await action(attempt);
      } on NonRetryableError {
        rethrow;
      } catch (e, st) {
        lastError = e;
        lastStack = st;
        if (attempt >= maxAttempts) break;
        await _wait(attempt);
      }
    }
    Error.throwWithStackTrace(
      lastError ?? StateError("RetryPolicy exhausted"),
      lastStack ?? StackTrace.current,
    );
  }

  Future<void> _wait(int attempt) {
    // attempt is 1-based; first wait uses initialBackoff (attempt=1).
    final raw = initialBackoff.inMilliseconds *
        math.pow(multiplier, attempt - 1).toDouble();
    final capped = raw > maxBackoff.inMilliseconds
        ? maxBackoff.inMilliseconds.toDouble()
        : raw;
    final d = Duration(milliseconds: capped.round());
    if (sleep != null) return sleep!(d);
    return Future<void>.delayed(d);
  }
}

/// Throw this from the retried operation to opt out of retry.
class NonRetryableError implements Exception {
  final String message;
  final int? statusCode;
  final Object? cause;
  NonRetryableError(this.message, {this.statusCode, this.cause});

  @override
  String toString() => "NonRetryableError($statusCode): $message";
}
