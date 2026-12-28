import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamora/features/catalog/domain/programme_reminder.dart';

const _prefsKey = 'programme_reminders_v1';

Future<String?> _readPrefs() => SharedPreferencesAsync().getString(_prefsKey);

Future<void> _writePrefs(String value) =>
    SharedPreferencesAsync().setString(_prefsKey, value);

/// [ProgrammeReminderRepository] backed by shared preferences as one
/// JSON list.
class PrefsProgrammeReminderRepository implements ProgrammeReminderRepository {
  /// Creates the repository; [reader] and [writer] are for tests.
  new({
    Future<String?> Function()? reader,
    Future<void> Function(String)? writer,
  }) : _reader = reader ?? _readPrefs,
       _writer = writer ?? _writePrefs;

  final Future<String?> Function() _reader;
  final Future<void> Function(String) _writer;

  @override
  Future<List<ProgrammeReminder>> load() async {
    final raw = await _reader();
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      return [
        if (decoded is List)
          for (final item in decoded) ?ProgrammeReminder.fromJson(item),
      ];
    } on FormatException {
      return const [];
    }
  }

  @override
  Future<void> save(List<ProgrammeReminder> reminders) => _writer(
    reminders.isEmpty
        ? ''
        : jsonEncode([for (final reminder in reminders) reminder.toJson()]),
  );
}
