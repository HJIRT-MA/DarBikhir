import 'package:shared_preferences/shared_preferences.dart';

/// Keys of the last places chosen on this device, the latest first. The position of the member is never kept.
abstract interface class RecentPlaces {
  Future<List<String>> read();
  Future<void> write(List<String> zoneKeys);
}

class StoredRecentPlaces implements RecentPlaces {
  StoredRecentPlaces();

  static const _key = 'explore_recent_places';

  final _preferences = SharedPreferencesAsync();

  @override
  Future<List<String>> read() async =>
      await _preferences.getStringList(_key) ?? const [];

  @override
  Future<void> write(List<String> zoneKeys) => zoneKeys.isEmpty
      ? _preferences.remove(_key)
      : _preferences.setStringList(_key, zoneKeys);
}
