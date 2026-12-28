import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/data/prefs_programme_reminder_repository.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/programme_reminder.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/programme_reminders.dart';

import 'reminder_fakes.dart';

final _now = DateTime.utc(2026, 12, 26, 18);

EpgProgramme _programme(String title, Duration from) => EpgProgramme(
  channelId: 'gol.es',
  title: title,
  start: _now.add(from),
  end: _now.add(from + const Duration(hours: 1)),
);

ProgrammeReminder _reminder(String title, Duration from) =>
    ProgrammeReminder.forProgramme(
      accountKey: 'a',
      channelId: 7,
      channelTitle: 'Gol TV',
      epgChannelId: 'gol.es',
      programme: _programme(title, from),
      now: _now,
    );

EpgGuide _guide(List<EpgProgramme> programmes) =>
    EpgGuide({'gol.es': programmes});

void main() {
  group('ProgrammeReminder', () {
    test('is announced five minutes early and again at the start', () {
      final reminder = _reminder('Partido', const Duration(minutes: 20));
      expect(reminder.notifyAt, _now.add(const Duration(minutes: 15)));

      final next = reminder.afterNoticeAt(reminder.notifyAt);
      expect(next?.id, reminder.id);
      expect(next?.notifyAt, reminder.start);
      expect(next?.afterNoticeAt(reminder.start), isNull);
    });

    test('with five minutes or less left, only at the start', () {
      for (final left in const [Duration(minutes: 5), Duration(minutes: 1)]) {
        final reminder = _reminder('Partido', left);
        expect(reminder.notifyAt, reminder.start);
      }
    });

    test('an early notice that comes after the start is the last one', () {
      final reminder = _reminder('Partido', const Duration(hours: 1));
      expect(reminder.afterNoticeAt(reminder.start), isNull);
    });

    test('its id says which account and channel to open', () {
      final id = _reminder('Partido', const Duration(hours: 1)).id;
      expect(parseReminderId(id), (accountKey: 'a', channelId: 7));
      expect(parseReminderId('cualquier cosa'), isNull);
    });

    test('says when it has already started', () {
      final reminder = _reminder('Partido', const Duration(hours: 1));
      expect(reminder.noticeLineAt(_now), endsWith('· Gol TV'));
      expect(reminder.noticeLineAt(reminder.start), 'Ya ha empezado · Gol TV');
    });
  });

  group('followGuide', () {
    const hour = Duration(hours: 1);
    const later = Duration(hours: 1, minutes: 20);

    test('a moved programme takes its reminder along', () {
      final next = followGuide(
        [_reminder('Partido', hour)],
        _guide([_programme('Partido', later)]),
        _now,
      ).single;
      expect(next.start, _now.add(later));
      expect(next.notifyAt, _now.add(const Duration(minutes: 75)));
    });

    test('an unmoved programme ignores its later repeats', () {
      final next = followGuide(
        [_reminder('Partido', hour)],
        _guide([_programme('Partido', hour), _programme('Partido', later)]),
        _now,
      ).single;
      expect(next.start, _now.add(hour));
    });

    test('a guide without the programme, or a distant repeat, keeps it', () {
      for (final guide in [
        EpgGuide.empty,
        _guide([_programme('Otro', later)]),
        _guide([_programme('Partido', const Duration(hours: 9))]),
      ]) {
        final next = followGuide([_reminder('Partido', hour)], guide, _now);
        expect(next.single.start, _now.add(hour));
      }
    });

    test('two reminders never merge into the same broadcast', () {
      final next = followGuide(
        [_reminder('Partido', hour), _reminder('Partido', later)],
        _guide([_programme('Partido', later)]),
        _now,
      );
      expect(next.map((r) => r.id).toSet(), hasLength(2));
    });

    test('finished programmes are dropped', () {
      final next = followGuide(
        [_reminder('Partido', hour)],
        EpgGuide.empty,
        _now.add(const Duration(hours: 3)),
      );
      expect(next, isEmpty);
    });
  });

  group('ProgrammeRemindersNotifier', () {
    late String? stored;
    late FakeAlarms alarms;

    ProviderContainer open({String account = 'a'}) {
      final container = ProviderContainer(
        overrides: [
          hiddenLiveCategoriesAccountKeyProvider.overrideWithValue(account),
          programmeReminderAlarmsProvider.overrideWithValue(alarms),
          programmeReminderRepositoryProvider.overrideWithValue(
            PrefsProgrammeReminderRepository(
              reader: () async => stored,
              writer: (value) async => stored = value,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    final channel = LiveChannel(id: 7, title: 'Gol TV FHD');
    final soon = DateTime.now().add(const Duration(hours: 2));
    final programme = EpgProgramme(
      channelId: 'gol.es',
      title: 'Partido',
      start: soon,
      end: soon.add(const Duration(hours: 1)),
    );

    setUp(() {
      stored = null;
      alarms = FakeAlarms();
    });

    test('a reminder is scheduled and survives a restart', () async {
      final reminder = await open()
          .read(programmeRemindersProvider.notifier)
          .add(channel, programme);
      expect(alarms.scheduled.keys, {reminder.id});

      final reopened = await open().read(programmeRemindersProvider.future);
      expect(reopened.single.id, reminder.id);
      expect(reopened.single.channelTitle, 'Gol TV');
    });

    test('another account does not see it', () async {
      await open()
          .read(programmeRemindersProvider.notifier)
          .add(channel, programme);
      expect(
        await open(account: 'b').read(programmeRemindersProvider.future),
        isEmpty,
      );
    });

    test('removing it cancels its alarm', () async {
      final notifier = open().read(programmeRemindersProvider.notifier);
      await notifier.remove(await notifier.add(channel, programme));
      expect(alarms.scheduled, isEmpty);
      expect(stored, isEmpty);
    });

    test('each notice comes once: early and at the start', () async {
      final container = open();
      final notifier = container.read(programmeRemindersProvider.notifier);
      final reminder = await notifier.add(channel, programme);
      expect(await notifier.takeDue(DateTime.now()), isEmpty);
      expect(
        (await notifier.takeDue(reminder.notifyAt)).single.id,
        reminder.id,
      );
      expect(await notifier.takeDue(reminder.notifyAt), isEmpty);
      // It stays, with its alarm, until the start.
      expect(alarms.scheduled, {reminder.id: reminder.start});

      expect((await notifier.takeDue(reminder.start)).single.id, reminder.id);
      expect(container.read(programmeRemindersProvider).value, isEmpty);
      expect(alarms.scheduled, isEmpty);
    });

    test('a notice the system already gave is not repeated', () async {
      final container = open();
      final notifier = container.read(programmeRemindersProvider.notifier);
      final reminder = await notifier.add(channel, programme);
      // The early one went out with the app closed.
      alarms.scheduled[reminder.id] = reminder.start;
      expect(await notifier.takeDue(reminder.notifyAt), isEmpty);
      expect(
        container.read(programmeRemindersProvider).value?.single.notifyAt,
        reminder.start,
      );

      // And so did the one at the start.
      alarms.scheduled.clear();
      expect(await notifier.takeDue(reminder.start), isEmpty);
      expect(container.read(programmeRemindersProvider).value, isEmpty);
    });

    test('two checks at once give a single notice', () async {
      final notifier = open().read(programmeRemindersProvider.notifier);
      final reminder = await notifier.add(channel, programme);
      final notices = await Future.wait([
        notifier.takeDue(reminder.notifyAt),
        notifier.takeDue(reminder.notifyAt),
      ]);
      expect(notices.expand((due) => due), hasLength(1));
    });

    test('one missed until the end is dropped in silence', () async {
      final container = open();
      final notifier = container.read(programmeRemindersProvider.notifier);
      final reminder = await notifier.add(channel, programme);
      expect(await notifier.takeDue(reminder.end), isEmpty);
      expect(container.read(programmeRemindersProvider).value, isEmpty);
    });

    test('damaged data reads as no reminders', () async {
      for (final damaged in ['{', '{}', '[1, {"account": 3}]']) {
        stored = damaged;
        expect(await open().read(programmeRemindersProvider.future), isEmpty);
      }
    });
  });
}
