import 'package:shared_preferences/shared_preferences.dart';

import 'key_value_store.dart';

/// KeyValueStore на SharedPreferences: работает и на Android, и в вебе
/// (localStorage). Данные приложения — это один JSON-снимок.
class SharedPreferencesStore implements KeyValueStore {
  final SharedPreferences prefs;

  SharedPreferencesStore(this.prefs);

  @override
  String? getString(String key) => prefs.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      prefs.setString(key, value);

  @override
  Future<void> remove(String key) => prefs.remove(key);
}
