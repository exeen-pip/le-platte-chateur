/// Абстракция key-value хранилища.
///
/// Реализации: SharedPreferencesStore (устройство/веб), MemoryStore (тесты).
abstract class KeyValueStore {
  String? getString(String key);
  Future<void> setString(String key, String value);
  Future<void> remove(String key);
}

/// Хранилище в памяти — для тестов и как fallback.
class MemoryStore implements KeyValueStore {
  final Map<String, String> _data = {};

  @override
  String? getString(String key) => _data[key];

  @override
  Future<void> setString(String key, String value) async {
    _data[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _data.remove(key);
  }
}
