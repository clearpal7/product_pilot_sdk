import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

// SDK-002: UserIdentity - anonymousId persistence + userId.
//
// `anonymousId` is generated once on first launch (UUID v4) and persisted via
// `shared_preferences`. `userId` is set by `ProductPilot.identify`.
class UserIdentity {
  static const String _kAnonKey = "_product_pilot_anonymous_id";
  static const String _kUserKey = "_product_pilot_user_id";

  String _anonymousId;
  String? _userId;
  final SharedPreferences _prefs;

  UserIdentity._(this._prefs, this._anonymousId, this._userId);

  String get anonymousId => _anonymousId;
  String? get userId => _userId;

  /// Loads or creates identity. Always returns a stable anonymousId.
  static Future<UserIdentity> load({SharedPreferences? prefs}) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    String? anon = p.getString(_kAnonKey);
    if (anon == null || anon.isEmpty) {
      anon = const Uuid().v4();
      await p.setString(_kAnonKey, anon);
    }
    final user = p.getString(_kUserKey);
    return UserIdentity._(p, anon, user);
  }

  Future<void> setUserId(String userId) async {
    _userId = userId;
    await _prefs.setString(_kUserKey, userId);
  }

  /// Clears identity and generates a fresh anonymousId.
  Future<void> reset() async {
    _userId = null;
    await _prefs.remove(_kUserKey);
    _anonymousId = const Uuid().v4();
    await _prefs.setString(_kAnonKey, _anonymousId);
  }
}
