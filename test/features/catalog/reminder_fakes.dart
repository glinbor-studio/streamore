import 'package:streamora/features/catalog/domain/programme_reminder.dart';

/// System alarms kept in memory.
class FakeAlarms implements ProgrammeReminderAlarms {
  Set<String> scheduled = {};
  String? opened;

  /// Simulates tapping a notification.
  void Function(String id)? onOpened;

  @override
  void listenOpened(void Function(String id)? handler) => onOpened = handler;

  @override
  bool get worksInBackground => true;

  @override
  Future<void> sync(List<ProgrammeReminder> reminders) async =>
      scheduled = {for (final reminder in reminders) reminder.id};

  @override
  Future<Set<String>?> pending() async => {...scheduled};

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<String?> takeOpened() async {
    final id = opened;
    opened = null;
    return id;
  }
}
