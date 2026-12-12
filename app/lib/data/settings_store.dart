import 'package:shared_preferences/shared_preferences.dart';

// інтерфейс для простих налаштувань (ключ -> значення). застосунок знає тільки його, а не shared_preferences
/// Сховище простих налаштувань (ключ -> значення). Застосунок залежить лише
/// від цього інтерфейсу; shared_preferences можна замінити без змін в інших місцях.
abstract class SettingsStore {
  String? getString(String key);
  double? getDouble(String key);
  bool? getBool(String key);
  int? getInt(String key);
  Future<void> setString(String key, String value);
  Future<void> setDouble(String key, double value);
  Future<void> setBool(String key, bool value);
  Future<void> setInt(String key, int value);
  Future<void> remove(String key);
}

// справжня реалізація: shared_preferences, зберігається на телефоні
/// Реалізація на shared_preferences (постійне сховище пристрою).
class PrefsSettingsStore implements SettingsStore {
  PrefsSettingsStore(this._p);
  final SharedPreferences _p;

  @override
  String? getString(String key) => _p.getString(key);
  @override
  double? getDouble(String key) => _p.getDouble(key);
  @override
  bool? getBool(String key) => _p.getBool(key);
  @override
  int? getInt(String key) => _p.getInt(key);
  @override
  Future<void> setString(String key, String value) => _p.setString(key, value);
  @override
  Future<void> setDouble(String key, double value) => _p.setDouble(key, value);
  @override
  Future<void> setBool(String key, bool value) => _p.setBool(key, value);
  @override
  Future<void> setInt(String key, int value) => _p.setInt(key, value);
  @override
  Future<void> remove(String key) => _p.remove(key);
}

// реалізація в пам'яті, для тестів (нічого не зберігає після закриття)
/// Реалізація в пам'яті (для тестів).
class MemorySettingsStore implements SettingsStore {
  final _m = <String, Object>{};

  @override
  String? getString(String key) => _m[key] as String?;
  @override
  double? getDouble(String key) => _m[key] as double?;
  @override
  bool? getBool(String key) => _m[key] as bool?;
  @override
  int? getInt(String key) => _m[key] as int?;
  @override
  Future<void> setString(String key, String value) async => _m[key] = value;
  @override
  Future<void> setDouble(String key, double value) async => _m[key] = value;
  @override
  Future<void> setBool(String key, bool value) async => _m[key] = value;
  @override
  Future<void> setInt(String key, int value) async => _m[key] = value;
  @override
  Future<void> remove(String key) async => _m.remove(key);
}
