import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamora/features/player/domain/watched_repository.dart';

/// Reads the stored JSON blob, or null when empty.
typedef WatchedBlobReader = Future<String?> Function();

/// Writes the JSON blob.
typedef WatchedBlobWriter = Future<void> Function(String value);

/// Preferences key of the stored blob.
const watchedPrefsKey = 'watched_items';

/// How many watched markers are kept.
const maxWatchedEntries = 5000;

Future<String?> _readPrefs() =>
    SharedPreferencesAsync().getString(watchedPrefsKey);

Future<void> _writePrefs(String value) =>
    SharedPreferencesAsync().setString(watchedPrefsKey, value);

/// [WatchedRepository] storing one JSON list in shared preferences.
///
/// Keys are local identifiers (`movie:12`, `episode:34`). No URL, credential
/// or title is stored. Reader and writer are injectable for tests.
class PrefsWatchedRepository implements WatchedRepository {
  /// Creates the repository.
  new({
    WatchedBlobReader reader = _readPrefs,
    WatchedBlobWriter writer = _writePrefs,
  }) : _read = reader,
       _write = writer;

  final WatchedBlobReader _read;
  final WatchedBlobWriter _write;

  @override
  Future<Set<String>> all() async {
    final raw = await _read();
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      return (jsonDecode(raw) as List<dynamic>).whereType<String>().toSet();
    } on Object {
      // Corrupted data must never break the app.
      return <String>{};
    }
  }

  @override
  Future<bool> isWatched(String key) async => (await all()).contains(key);

  @override
  Future<void> setWatched(String key, bool watched) async {
    final keys = await all();
    if (watched) {
      keys.add(key);
    } else {
      keys.remove(key);
    }
    await _persist(keys.take(maxWatchedEntries).toSet());
  }

  @override
  Future<void> clear() => _persist(<String>{});

  Future<void> _persist(Set<String> keys) =>
      _write(jsonEncode(keys.toList()..sort()));
}
