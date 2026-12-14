import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/weather_models.dart';

/// Kayıtlı konumları cihazda saklar.
class LocationStore {
  static const _key = 'saved_locations_v1';

  /// Hiç kaydedilmemişse (ilk açılış) veya veri bozuksa null.
  Future<List<SavedLocation>?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as List)
          .cast<Map<String, dynamic>>()
          .map(SavedLocation.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> save(List<SavedLocation> locations) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode([for (final l in locations) l.toJson()]),
    );
  }
}
