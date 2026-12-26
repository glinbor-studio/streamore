import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:streamora/features/catalog/data/android_reminder_alarms.dart';
import 'package:streamora/features/catalog/data/prefs_programme_reminder_repository.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/programme_reminder.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';

/// Where reminders are stored. Override in tests.
final programmeReminderRepositoryProvider =
    Provider<ProgrammeReminderRepository>(
      (ref) => PrefsProgrammeReminderRepository(),
    );

/// Background notices of this platform. Override in tests.
final programmeReminderAlarmsProvider = Provider<ProgrammeReminderAlarms>(
  (ref) => Platform.isAndroid
      ? const AndroidReminderAlarms()
      : const NoReminderAlarms(),
);

/// Pending reminders of the current account, soonest first.
final programmeRemindersProvider =
    AsyncNotifierProvider<ProgrammeRemindersNotifier, List<ProgrammeReminder>>(
      ProgrammeRemindersNotifier.new,
    );

/// Loads and updates the pending reminders, keeping the stored list
/// and the system alarms in step.
class ProgrammeRemindersNotifier
    extends AsyncNotifier<List<ProgrammeReminder>> {
  /// Creates the notifier.
  new();

  String _accountKey = '';

  ProgrammeReminderRepository get _repo =>
      ref.read(programmeReminderRepositoryProvider);

  ProgrammeReminderAlarms get _alarms =>
      ref.read(programmeReminderAlarmsProvider);

  @override
  Future<List<ProgrammeReminder>> build() async {
    _accountKey = ref.watch(hiddenLiveCategoriesAccountKeyProvider);
    final repo = ref.watch(programmeReminderRepositoryProvider);
    final now = DateTime.now();
    try {
      return [
        for (final reminder in await repo.load())
          if (reminder.accountKey == _accountKey && reminder.end.isAfter(now))
            reminder,
      ];
    } on Object {
      // A broken store must not break the guide.
      return const [];
    }
  }

  /// Adds a reminder of [programme] in [channel] and returns it.
  Future<ProgrammeReminder> add(
    LiveChannel channel,
    EpgProgramme programme,
  ) async {
    final reminder = ProgrammeReminder.forProgramme(
      accountKey: _accountKey,
      channelId: channel.id,
      channelTitle: cleanTitle(channel.title),
      epgChannelId: programme.channelId,
      programme: programme,
      now: DateTime.now(),
    );
    await _update(
      (reminders) => [
        for (final other in reminders)
          if (other.id != reminder.id) other,
        reminder,
      ],
    );
    return reminder;
  }

  /// Puts [reminder] back after undoing its removal.
  Future<void> restore(ProgrammeReminder reminder) => _update(
    (reminders) => [
      for (final other in reminders)
        if (other.id != reminder.id) other,
      reminder,
    ],
  );

  /// Removes [reminder].
  Future<void> remove(ProgrammeReminder reminder) => _update(
    (reminders) => [
      for (final other in reminders)
        if (other.id != reminder.id) other,
    ],
  );

  /// Follows the schedule changes of a freshly downloaded [guide].
  Future<void> followSchedule(EpgGuide guide) async {
    final current = state.value ?? await future;
    if (current.isEmpty || guide.isEmpty) return;
    final next = followGuide(current, guide, DateTime.now());
    final before = [for (final reminder in current) reminder.id];
    final after = [for (final reminder in next) reminder.id];
    if (before.join('\n') != after.join('\n')) await _update((_) => next);
  }

  /// Takes the reminders to announce inside the app at [now]. They
  /// leave the list, so each one is announced once: those the system
  /// already announced are dropped without a second notice.
  Future<List<ProgrammeReminder>> takeDue(DateTime now) async {
    final current = state.value ?? await future;
    final due = [
      for (final reminder in current)
        if (reminder.isDueAt(now)) reminder,
    ];
    if (due.isEmpty) return const [];
    final waiting = await _alarms.pending();
    final taken = {for (final reminder in due) reminder.id};
    await _update(
      (reminders) => [
        for (final reminder in reminders)
          if (!taken.contains(reminder.id)) reminder,
      ],
    );
    return [
      for (final reminder in due)
        if (now.isBefore(reminder.end) &&
            (waiting == null || waiting.contains(reminder.id)))
          reminder,
    ];
  }

  /// Schedules the stored reminders again, in case the system lost them.
  /// Due ones are left alone: [takeDue] decides about them.
  Future<void> resync() async {
    final current = state.value ?? await future;
    final now = DateTime.now();
    if (current.any((reminder) => reminder.isDueAt(now))) return;
    await _alarms.sync(current);
  }

  /// Removes every reminder and its alarm. Used by sign-out.
  Future<void> clear() async {
    await _alarms.sync(const []);
    await _repo.save(const []);
  }

  Future<void> _update(
    List<ProgrammeReminder> Function(List<ProgrammeReminder>) change,
  ) async {
    final next = change(state.value ?? await future)
      ..sort((a, b) => a.start.compareTo(b.start));
    state = AsyncData(next);
    unawaited(_alarms.sync(next));
    try {
      await _repo.save(next);
    } on Object {
      // The reminder still works in this session.
    }
  }
}
