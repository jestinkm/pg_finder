import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/location_preset.dart';

/// Persists per-user selected location and favourite PG IDs locally.
class UserPreferencesService {
  static String _locationKey(String userId) => 'pg_finder_location_$userId';
  static String _favouritesKey(String userId) => 'pg_finder_favourites_$userId';

  Future<SelectedLocation> getSelectedLocation(String userId) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_locationKey(userId));
    if (raw == null || raw.isEmpty) {
      return SelectedLocation.defaultLocation;
    }

    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return SelectedLocation.fromJson(decoded);
      }
    } catch (_) {}

    return SelectedLocation.defaultLocation;
  }

  Future<void> saveSelectedLocation(
    String userId,
    SelectedLocation location,
  ) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_locationKey(userId), jsonEncode(location.toJson()));
  }

  Future<Set<String>> getFavouriteIds(String userId) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> list =
        prefs.getStringList(_favouritesKey(userId)) ?? const <String>[];
    return list.toSet();
  }

  Future<void> saveFavouriteIds(String userId, Set<String> ids) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favouritesKey(userId), ids.toList());
  }
}

