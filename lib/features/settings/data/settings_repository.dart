import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_settings.dart';

/// Persists non-secret preferences. Emergency contacts are NOT stored here
/// (see ContactsRepository, which uses encrypted storage).
class SettingsRepository {
  static const _key = 'app_settings_v1';

  Future<AppSettings> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return const AppSettings();
    try {
      return AppSettings.fromMap((jsonDecode(raw) as Map).cast<String, Object?>());
    } catch (_) {
      return const AppSettings(); // corrupted -> safe defaults
    }
  }

  Future<void> save(AppSettings s) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode(s.toMap()));
  }
}
