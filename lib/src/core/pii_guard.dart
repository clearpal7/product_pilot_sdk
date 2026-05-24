// SDK-015: PII Guard per LLD §14.1 + §14.2 (client-side first line)
//
// Drops properties whose keys exactly match the PII blacklist
// (case-insensitive, hyphens normalised to underscores).
// Strategy is intentionally identical to Backend PiiMaskingService.kt
// so behaviour is consistent across the stack.
class PiiGuard {
  static const _blacklist = <String>{
    // password
    "password", "passwd", "pwd",
    // email
    "email", "e_mail",
    // phone
    "phone", "phonenumber", "phone_number", "tel", "telephone",
    "mobile", "mobilenumber", "mobile_number",
    // address
    "address", "addr", "street", "zipcode", "zip_code",
    "postalcode", "postal_code",
    // card
    "card", "cardnumber", "card_number",
    "creditcard", "credit_card", "cvv", "cvc",
    // SSN / resident registration
    "ssn", "socialsecuritynumber", "social_security_number",
    "residentnumber", "resident_number",
    "residentregistrationnumber", "resident_registration_number",
    // Name variants (NOT bare 'name')
    "firstname", "first_name", "lastname", "last_name",
    "fullname", "full_name",
    "username", "user_name",
    "displayname", "display_name",
  };

  final void Function(String message)? onDrop;

  const PiiGuard({this.onDrop});

  /// Returns a new map with any blacklisted keys removed.
  /// If [input] is null or empty, returns it unchanged.
  ///
  /// Matching is case-insensitive exact match after normalising hyphens
  /// to underscores — identical to Backend PiiMaskingService behaviour.
  Map<String, dynamic>? sanitize(Map<String, dynamic>? input) {
    if (input == null || input.isEmpty) return input;
    final out = <String, dynamic>{};
    for (final entry in input.entries) {
      final normalized = entry.key.toLowerCase().replaceAll("-", "_");
      if (_blacklist.contains(normalized)) {
        onDrop?.call("PII guard dropped key: ${entry.key}");
        continue;
      }
      out[entry.key] = entry.value;
    }
    return out;
  }
}
