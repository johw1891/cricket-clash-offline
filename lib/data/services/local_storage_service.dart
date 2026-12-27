import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Stateless wrapper around SharedPreferences for 100% offline local storage.
class LocalStorageService {
  static const String _careerStatsKey = 'cricket_clash_career_stats_v1';
  static const String _settingsKey = 'cricket_clash_settings_v1';

  Future<Map<String, dynamic>?> readJson(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> writeJson(String key, Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(data));
  }

  Future<void> remove(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }

  Future<Map<String, dynamic>?> loadCareerStatsJson() =>
      readJson(_careerStatsKey);

  Future<void> saveCareerStatsJson(Map<String, dynamic> json) =>
      writeJson(_careerStatsKey, json);

  Future<void> clearCareerStats() => remove(_careerStatsKey);

  Future<Map<String, dynamic>?> loadSettingsJson() => readJson(_settingsKey);

  Future<void> saveSettingsJson(Map<String, dynamic> json) =>
      writeJson(_settingsKey, json);
}
