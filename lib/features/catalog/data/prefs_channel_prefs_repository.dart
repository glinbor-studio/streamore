import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamora/features/catalog/domain/channel_prefs.dart';

/// Preferences key of the stored blob.
const channelPrefsKey = 'channel_prefs_v1';

Future<String?> _readPrefs() =>
    SharedPreferencesAsync().getString(channelPrefsKey);

Future<void> _writePrefs(String value) =>
    SharedPreferencesAsync().setString(channelPrefsKey, value);

/// [ChannelPrefsRepository] backed by shared preferences as one JSON blob.
class PrefsChannelPrefsRepository implements ChannelPrefsRepository {
  /// Creates the repository; [reader] and [writer] are for tests.
  new({
    Future<String?> Function()? reader,
    Future<void> Function(String)? writer,
  }) : _reader = reader ?? _readPrefs,
       _writer = writer ?? _writePrefs;

  final Future<String?> Function() _reader;
  final Future<void> Function(String) _writer;

  @override
  Future<ChannelPrefs> load() async {
    final raw = await _reader();
    if (raw == null || raw.isEmpty) return const ChannelPrefs();
    try {
      return ChannelPrefs.fromJson(jsonDecode(raw));
    } on FormatException {
      return const ChannelPrefs();
    }
  }

  @override
  Future<void> save(ChannelPrefs prefs) => _writer(jsonEncode(prefs.toJson()));

  @override
  Future<void> clear() => _writer('');
}
