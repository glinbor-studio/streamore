import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';

/// Preferences key of the stored blob.
const hiddenLiveCategoriesPrefsKey = 'hidden_live_categories_v1';

Future<String?> _readPrefs() =>
    SharedPreferencesAsync().getString(hiddenLiveCategoriesPrefsKey);

Future<void> _writePrefs(String value) =>
    SharedPreferencesAsync().setString(hiddenLiveCategoriesPrefsKey, value);

/// [HiddenLiveCategoriesRepository] backed by shared preferences as
/// one JSON blob mapping account key to hidden category ids.
///
/// Signing out does not clear it on purpose: the selection belongs to
/// the account (see [hiddenLiveCategoriesAccountKey]) and is waiting
/// when the same account signs back in.
class PrefsHiddenLiveCategoriesRepository
    implements HiddenLiveCategoriesRepository {
  /// Creates the repository; [reader] and [writer] are for tests.
  new({
    Future<String?> Function()? reader,
    Future<void> Function(String)? writer,
  }) : _reader = reader ?? _readPrefs,
       _writer = writer ?? _writePrefs;

  final Future<String?> Function() _reader;
  final Future<void> Function(String) _writer;

  Future<Map<String, dynamic>> _blob() async {
    final raw = await _reader();
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : {};
    } on FormatException {
      return {};
    }
  }

  @override
  Future<HiddenLiveCategories> load(String accountKey) async =>
      HiddenLiveCategories.fromJson((await _blob())[accountKey]);

  @override
  Future<void> save(String accountKey, HiddenLiveCategories hidden) async {
    final blob = await _blob();
    if (hidden.isEmpty) {
      blob.remove(accountKey);
    } else {
      blob[accountKey] = hidden.toJson();
    }
    await _writer(blob.isEmpty ? '' : jsonEncode(blob));
  }
}
