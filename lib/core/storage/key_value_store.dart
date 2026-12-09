import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal persistence abstraction so repositories don't depend on
/// SharedPreferences directly and tests can use [InMemoryKeyValueStore].
abstract interface class KeyValueStore {
  String? read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
}

class SharedPreferencesStore implements KeyValueStore {
  SharedPreferencesStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  String? read(String key) => _prefs.getString(key);

  @override
  Future<void> write(String key, String value) async {
    final ok = await _prefs.setString(key, value);
    if (!ok) throw StorageException('Failed to write "$key"');
  }

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

/// Non-persistent store: used in tests, and as a fallback if the platform
/// store cannot be opened (the app still works, it just won't persist).
class InMemoryKeyValueStore implements KeyValueStore {
  InMemoryKeyValueStore([Map<String, String>? initial]) : _data = {...?initial};

  final Map<String, String> _data;

  @override
  String? read(String key) => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;

  @override
  Future<void> remove(String key) async => _data.remove(key);
}

class StorageException implements Exception {
  StorageException(this.message);
  final String message;

  @override
  String toString() => 'StorageException: $message';
}

/// JSON helpers shared by repositories. Corrupt data is reported and
/// treated as missing, so a bad write can never brick app start-up.
extension JsonKeyValueStore on KeyValueStore {
  Object? readJson(String key) {
    final raw = read(key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } on FormatException catch (e) {
      debugPrint('Ignoring corrupt data for "$key": $e');
      return null;
    }
  }

  Future<void> writeJson(String key, Object? value) =>
      write(key, jsonEncode(value));
}

/// Opens the platform store, falling back to memory if it is unavailable.
Future<KeyValueStore> openKeyValueStore() async {
  try {
    return SharedPreferencesStore(await SharedPreferences.getInstance());
  } catch (e) {
    debugPrint('Persistent storage unavailable, using memory: $e');
    return InMemoryKeyValueStore();
  }
}
