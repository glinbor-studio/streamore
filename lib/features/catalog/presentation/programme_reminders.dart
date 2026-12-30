import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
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
    final now = clock.now();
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
      now: clock.now(),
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
    final next = followGuide(current, guide, clock.now());
    final before = [for (final reminder in current) reminder.id];
    final after = [for (final reminder in next) reminder.id];
    if (before.join('\n') != after.join('\n')) await _update((_) => next);
  }

  /// Takes the reminders to announce inside the app at [now]. Each one
  /// moves on to its next notice, or leaves the list after the one at
  /// the start; notices the system already gave are not repeated.
  Future<List<ProgrammeReminder>> takeDue(DateTime now) async {
    List<ProgrammeReminder> dueIn(List<ProgrammeReminder> reminders) => [
      for (final reminder in reminders)
        if (reminder.isDueAt(now)) reminder,
    ];
    if (dueIn(state.value ?? await future).isEmpty) return const [];
    final waiting = await _alarms.pending();
    // Read again after waiting: another check may have taken them.
    final due = dueIn(state.value ?? await future);
    if (due.isEmpty) return const [];
    await _update(
      (reminders) => [
        for (final reminder in reminders)
          if (!reminder.isDueAt(now))
            reminder
          else
            ?reminder.afterNoticeAt(now),
      ],
    );
    bool given(ProgrammeReminder reminder) {
      if (waiting == null) return false;
      final next = waiting[reminder.id];
      return next == null || next.isAfter(now);
    }

    return [
      for (final reminder in due)
        if (now.isBefore(reminder.end) && !given(reminder)) reminder,
    ];
  }

  /// Schedules the stored reminders again, in case the system lost them.
  /// Due ones are left alone: [takeDue] decides about them.
  Future<void> resync() async {
    final current = state.value ?? await future;
    final now = clock.now();
    if (current.any((reminder) => reminder.isDueAt(now))) return;
    await _alarms.sync(current);
  }

  /// Takes over the reminders stored for the account [from], which is
  /// this same one before its address changed.
  Future<void> adopt(String from) async {
    // Waits for the reload under the new key, so it cannot win later.
    await future;
    final adopted = [
      for (final reminder in await _repo.load())
        if (reminder.accountKey == from) reminder.ofAccount(_accountKey),
    ];
    if (adopted.isEmpty) return;
    await _update((reminders) => [...reminders, ...adopted]);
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
