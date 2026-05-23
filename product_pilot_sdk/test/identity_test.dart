import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:product_pilot_sdk/src/model/user_identity.dart';

// SDK-002 + SDK-011 (LLD §19.1 case 1):
// init 시 anonymousId 생성 + UUID v4 형식 + 영속화 확인.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // RFC 4122 v4 UUID regex
  final uuidV4 =
      RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('first load generates UUID v4 anonymousId and persists it', () async {
    final id = await UserIdentity.load();
    expect(id.anonymousId, isNotEmpty);
    expect(uuidV4.hasMatch(id.anonymousId), isTrue,
        reason: "anonymousId must be UUID v4: ${id.anonymousId}");

    // Verify persistence by re-loading.
    final id2 = await UserIdentity.load();
    expect(id2.anonymousId, equals(id.anonymousId));
  });

  test('userId is null initially and persists when set', () async {
    final id = await UserIdentity.load();
    expect(id.userId, isNull);

    await id.setUserId("user_123");
    expect(id.userId, equals("user_123"));

    final id2 = await UserIdentity.load();
    expect(id2.userId, equals("user_123"));
  });

  test('reset clears userId and rotates anonymousId', () async {
    final id = await UserIdentity.load();
    final oldAnon = id.anonymousId;
    await id.setUserId("user_a");

    await id.reset();
    expect(id.userId, isNull);
    expect(id.anonymousId, isNot(equals(oldAnon)));
    expect(uuidV4.hasMatch(id.anonymousId), isTrue);
  });
}
