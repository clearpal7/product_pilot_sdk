import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../model/product_pilot_event.dart';

// SDK-013: LocalEventStorage per LLD §6.9 (MVP 1차 - short-term)
//
// Persists events that failed to send so they can be retried after a restart.
// Stored as JSON-encoded list under a single shared_preferences key.
class LocalEventStorage {
  static const String _key = "_product_pilot_pending_events";

  final SharedPreferences _prefs;

  LocalEventStorage(this._prefs);

  static Future<LocalEventStorage> load({SharedPreferences? prefs}) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    return LocalEventStorage(p);
  }

  /// Persists `events`. Overwrites prior contents.
  Future<void> save(List<ProductPilotEvent> events) async {
    try {
      final encoded = jsonEncode(events.map((e) => e.toJson()).toList());
      await _prefs.setString(_key, encoded);
    } catch (_) {
      // Never crash the host app on storage failure.
    }
  }

  /// Reads previously saved events; empty list if none / on error.
  Future<List<ProductPilotEvent>> load_() async {
    try {
      final raw = _prefs.getString(_key);
      if (raw == null || raw.isEmpty) return <ProductPilotEvent>[];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <ProductPilotEvent>[];
      return decoded
          .whereType<Map>()
          .map((m) => ProductPilotEvent.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return <ProductPilotEvent>[];
    }
  }

  Future<void> clear() async {
    try {
      await _prefs.remove(_key);
    } catch (_) {
      // ignore
    }
  }

  /// Append events to existing storage (best-effort union).
  Future<void> append(List<ProductPilotEvent> events) async {
    if (events.isEmpty) return;
    final existing = await load_();
    existing.addAll(events);
    await save(existing);
  }
}
