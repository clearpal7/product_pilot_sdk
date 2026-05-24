import 'package:flutter_test/flutter_test.dart';

import 'package:product_pilot_sdk/src/core/pii_guard.dart';

// SDK-015: PII Guard tests (LLD §14.1).
// Strategy: case-insensitive EXACT match after hyphen→underscore normalisation.
// Identical to Backend PiiMaskingService.kt behaviour.
void main() {
  group('PiiGuard.sanitize — blacklisted keys are dropped', () {
    test('drops exact blacklist keys (case-insensitive)', () {
      final dropped = <String>[];
      final g = PiiGuard(onDrop: dropped.add);
      final out = g.sanitize({
        "password": "secret",
        "Email": "a@b.com",
        "phone": "010-...",
        "amount": 100,
      })!;

      expect(out.containsKey("password"), isFalse);
      expect(out.containsKey("Email"), isFalse);
      expect(out.containsKey("phone"), isFalse);
      expect(out["amount"], equals(100));
      expect(dropped, isNotEmpty);
    });

    test('drops name-variant keys that are on the blacklist', () {
      const g = PiiGuard();
      final out = g.sanitize({
        "firstName": "John",
        "first_name": "John",
        "lastName": "Doe",
        "last_name": "Doe",
        "fullName": "John Doe",
        "full_name": "John Doe",
        "username": "jdoe",
        "user_name": "jdoe",
        "displayName": "JD",
        "display_name": "JD",
      })!;

      expect(out.containsKey("firstName"), isFalse, reason: "firstName is blacklisted");
      expect(out.containsKey("first_name"), isFalse, reason: "first_name is blacklisted");
      expect(out.containsKey("lastName"), isFalse, reason: "lastName is blacklisted");
      expect(out.containsKey("last_name"), isFalse, reason: "last_name is blacklisted");
      expect(out.containsKey("fullName"), isFalse, reason: "fullName is blacklisted");
      expect(out.containsKey("full_name"), isFalse, reason: "full_name is blacklisted");
      expect(out.containsKey("username"), isFalse, reason: "username is blacklisted");
      expect(out.containsKey("user_name"), isFalse, reason: "user_name is blacklisted");
      expect(out.containsKey("displayName"), isFalse, reason: "displayName is blacklisted");
      expect(out.containsKey("display_name"), isFalse, reason: "display_name is blacklisted");
    });

    test('bare name key is NOT dropped (not in blacklist)', () {
      const g = PiiGuard();
      final out = g.sanitize({"name": "Widget"})!;
      expect(out.containsKey("name"), isTrue,
          reason: "bare 'name' is not a PII key — only specific name variants are");
    });

    test('composite keys that CONTAIN a blacklist word pass through (no substring match)', () {
      const g = PiiGuard();
      final out = g.sanitize({
        "eventName": "click",
        "screenName": "Home",
        "productName": "Widget",
        "fileName": "report.pdf",
        "userEmail": "a@b.com", // compound — exact normalised form is "useremail", not in list
      })!;

      expect(out["eventName"], equals("click"),
          reason: "eventName is not a blacklisted key");
      expect(out["screenName"], equals("Home"),
          reason: "screenName is not a blacklisted key");
      expect(out["productName"], equals("Widget"),
          reason: "productName is not a blacklisted key");
      expect(out["fileName"], equals("report.pdf"),
          reason: "fileName is not a blacklisted key");
      expect(out["userEmail"], equals("a@b.com"),
          reason: "userEmail is not a blacklisted key — only bare 'email' / 'e_mail' are");
    });

    test('hyphen-delimited keys are normalised and matched', () {
      const g = PiiGuard();
      final out = g.sanitize({
        "first-name": "Jane",  // normalises to first_name → blacklisted
        "event-name": "click", // normalises to event_name → not blacklisted
      })!;

      expect(out.containsKey("first-name"), isFalse,
          reason: "first-name normalises to first_name which is blacklisted");
      expect(out["event-name"], equals("click"),
          reason: "event-name normalises to event_name which is not blacklisted");
    });
  });

  group('PiiGuard.sanitize — edge cases', () {
    test('returns null when input is null', () {
      const g = PiiGuard();
      expect(g.sanitize(null), isNull);
    });

    test('returns empty map when input is empty', () {
      const g = PiiGuard();
      expect(g.sanitize(<String, dynamic>{}), isEmpty);
    });

    test('safe keys pass through unchanged', () {
      const g = PiiGuard();
      final out = g.sanitize({"plan": "pro", "count": 3, "name": "Acme"});
      expect(out, equals({"plan": "pro", "count": 3, "name": "Acme"}));
    });

    test('onDrop callback is invoked for each dropped key', () {
      final dropped = <String>[];
      final g = PiiGuard(onDrop: dropped.add);
      g.sanitize({"password": "x", "email": "y", "safe": "z"});
      expect(dropped.length, equals(2));
    });

    test('null onDrop does not throw', () {
      const g = PiiGuard();
      expect(
        () => g.sanitize({"password": "x"}),
        returnsNormally,
      );
    });
  });
}
