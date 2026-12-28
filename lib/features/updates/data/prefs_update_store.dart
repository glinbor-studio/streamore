import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamora/features/updates/domain/update_store.dart';

const _prefsKey = 'update_notice_v1';

Future<String?> _readPrefs() => SharedPreferencesAsync().getString(_prefsKey);

Future<void> _writePrefs(String value) =>
    SharedPreferencesAsync().setString(_prefsKey, value);

/// [UpdateStore] backed by shared preferences as one JSON blob.
///
/// Signing out does not clear it on purpose: the silenced version
/// and the daily cache belong to the device, not to an account.
class PrefsUpdateStore implements UpdateStore {
  /// Creates the store; [reader] and [writer] are for tests.
  new({
    Future<String?> Function()? reader,
    Future<void> Function(String)? writer,
  }) : _reader = reader ?? _readPrefs,
       _writer = writer ?? _writePrefs;

  final Future<String?> Function() _reader;
  final Future<void> Function(String) _writer;

  @override
  Future<StoredUpdateState> load() async {
    final raw = await _reader();
    if (raw == null || raw.isEmpty) return const StoredUpdateState();
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic>
          ? StoredUpdateState.fromJson(decoded)
          : const StoredUpdateState();
    } on FormatException {
      return const StoredUpdateState();
    }
  }

  @override
  Future<void> save(StoredUpdateState state) =>
      _writer(jsonEncode(state.toJson()));
}
