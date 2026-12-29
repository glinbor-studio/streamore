import 'package:meta/meta.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/epg_grid.dart';
import 'package:streamora/shared/text_normalizer.dart';

/// How long before the start the first notice of a reminder comes.
/// The second one always comes at the start.
const programmeReminderLead = Duration(minutes: 5);

/// A programme that moved further than this is another broadcast.
const _maxShift = Duration(hours: 3);

/// A future programme the user asked to be told about.
@immutable
class ProgrammeReminder {
  /// Creates a reminder.
  const new({
    required this.accountKey,
    required this.channelId,
    required this.channelTitle,
    required this.title,
    required this.start,
    required this.end,
    required this.notifyAt,
    this.epgChannelId,
  });

  /// Reminder of [programme] in channel [channelId], announced
  /// [programmeReminderLead] before it starts and again when it starts,
  /// or only when it starts if the first moment has passed at [now].
  factory forProgramme({
    required String accountKey,
    required int channelId,
    required String channelTitle,
    required String? epgChannelId,
    required EpgProgramme programme,
    required DateTime now,
  }) => ProgrammeReminder(
    accountKey: accountKey,
    channelId: channelId,
    channelTitle: channelTitle,
    epgChannelId: epgChannelId,
    title: programme.title,
    start: programme.start,
    end: programme.end,
    notifyAt: _notifyAt(programme.start, now),
  );

  /// Reads a stored reminder, or null when it is malformed.
  static ProgrammeReminder? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final accountKey = value['account'];
    final channelId = value['channel'];
    final channelTitle = value['channelTitle'];
    final title = value['title'];
    final start = value['start'];
    final end = value['end'];
    final notifyAt = value['notifyAt'];
    if (accountKey is! String ||
        channelId is! int ||
        channelTitle is! String ||
        title is! String ||
        start is! int ||
        end is! int ||
        notifyAt is! int) {
      return null;
    }
    final epgChannelId = value['epg'];
    return ProgrammeReminder(
      accountKey: accountKey,
      channelId: channelId,
      channelTitle: channelTitle,
      epgChannelId: epgChannelId is String ? epgChannelId : null,
      title: title,
      start: _instant(start),
      end: _instant(end),
      notifyAt: _instant(notifyAt),
    );
  }

  static DateTime _instant(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

  static DateTime _notifyAt(DateTime start, DateTime now) {
    final early = start.subtract(programmeReminderLead);
    return early.isAfter(now) ? early : start;
  }

  /// Account the channel belongs to: a hash, never the credentials.
  final String accountKey;

  /// Channel to open.
  final int channelId;

  /// Channel name for the notice.
  final String channelTitle;

  /// Guide channel identifier, to follow schedule changes.
  final String? epgChannelId;

  /// Programme title.
  final String title;

  /// Start instant.
  final DateTime start;

  /// End instant.
  final DateTime end;

  /// Instant of its next notice: the early one or the start.
  final DateTime notifyAt;

  /// Identifies the reminder by account, channel and start. It travels
  /// with the notification so a tap knows what to open.
  String get id => '$accountKey|$channelId|${start.millisecondsSinceEpoch}';

  /// Whether its next notice is due at [now], even if it is over.
  bool isDueAt(DateTime now) => !now.isBefore(notifyAt);

  /// What is left of it after giving its notice at [now]: the one at
  /// the start, or null when that was it.
  ProgrammeReminder? afterNoticeAt(DateTime now) => now.isBefore(start)
      ? ProgrammeReminder(
          accountKey: accountKey,
          channelId: channelId,
          channelTitle: channelTitle,
          epgChannelId: epgChannelId,
          title: title,
          start: start,
          end: end,
          notifyAt: start,
        )
      : null;

  /// Copy that belongs to [accountKey].
  ProgrammeReminder ofAccount(String accountKey) => ProgrammeReminder(
    accountKey: accountKey,
    channelId: channelId,
    channelTitle: channelTitle,
    epgChannelId: epgChannelId,
    title: title,
    start: start,
    end: end,
    notifyAt: notifyAt,
  );

  /// Copy following [programme] to its new times.
  ProgrammeReminder movedTo(EpgProgramme programme, DateTime now) =>
      ProgrammeReminder(
        accountKey: accountKey,
        channelId: channelId,
        channelTitle: channelTitle,
        epgChannelId: epgChannelId,
        title: title,
        start: programme.start,
        end: programme.end,
        notifyAt: _notifyAt(programme.start, now),
      );

  /// When and where, for the notice shown at [now]: «A las 21:00 ·
  /// Gol TV», in local time.
  String noticeLineAt(DateTime now) => now.isBefore(start)
      ? 'A las ${epgClock(start)} · $channelTitle'
      : 'Ya ha empezado · $channelTitle';

  /// JSON form for storage.
  Map<String, Object?> toJson() => {
    'account': accountKey,
    'channel': channelId,
    'channelTitle': channelTitle,
    'epg': ?epgChannelId,
    'title': title,
    'start': start.millisecondsSinceEpoch,
    'end': end.millisecondsSinceEpoch,
    'notifyAt': notifyAt.millisecondsSinceEpoch,
  };
}

/// Account and channel of a [ProgrammeReminder.id], or null when
/// [id] is not one.
({String accountKey, int channelId})? parseReminderId(String id) {
  final parts = id.split('|');
  if (parts.length != 3) return null;
  final channelId = int.tryParse(parts[1]);
  if (channelId == null) return null;
  return (accountKey: parts[0], channelId: channelId);
}

/// [reminders] after checking them against a fresh [guide]: a
/// programme that moved takes its reminder along, and finished ones
/// are dropped. One the guide no longer lists keeps its time, because
/// guides are often incomplete.
List<ProgrammeReminder> followGuide(
  List<ProgrammeReminder> reminders,
  EpgGuide guide,
  DateTime now,
) {
  final taken = {for (final reminder in reminders) reminder.id};
  final result = <ProgrammeReminder>[];
  for (final reminder in reminders) {
    if (!reminder.end.isAfter(now)) continue;
    final moved = _movedProgramme(reminder, guide, now);
    if (moved == null) {
      result.add(reminder);
      continue;
    }
    final next = reminder.movedTo(moved, now);
    // Another broadcast with its own reminder is not a move.
    result.add(taken.add(next.id) ? next : reminder);
  }
  return result;
}

EpgProgramme? _movedProgramme(
  ProgrammeReminder reminder,
  EpgGuide guide,
  DateTime now,
) {
  final title = TextNormalizer.normalize(reminder.title);
  EpgProgramme? nearest;
  Duration? shift;
  for (final programme in guide.programmesFor([reminder.epgChannelId])) {
    if (TextNormalizer.normalize(programme.title) != title) continue;
    // Still where it was: nothing moved.
    if (programme.start.isAtSameMomentAs(reminder.start)) return null;
    if (!programme.start.isAfter(now)) continue;
    final distance = programme.start.difference(reminder.start).abs();
    if (distance > _maxShift) continue;
    if (shift == null || distance < shift) {
      nearest = programme;
      shift = distance;
    }
  }
  return nearest;
}

/// Stores the reminders on the device.
abstract interface class ProgrammeReminderRepository {
  /// Every stored reminder.
  Future<List<ProgrammeReminder>> load();

  /// Replaces the stored reminders.
  Future<void> save(List<ProgrammeReminder> reminders);
}

/// Announces reminders while the app is closed, where the system can.
abstract interface class ProgrammeReminderAlarms {
  /// Whether a notification reaches the user with the app closed.
  bool get worksInBackground;

  /// Schedules exactly [reminders], cancelling any other.
  Future<void> sync(List<ProgrammeReminder> reminders);

  /// Next notice the system still has to give for each reminder id, or
  /// null when it cannot tell.
  Future<Map<String, DateTime>?> pending();

  /// Asks for the notification permission; false when it is denied.
  Future<bool> requestPermission();

  /// Whether to explain now that notices can come late without the
  /// exact alarm permission. True at most once per device.
  Future<bool> shouldAskExact();

  /// Opens the system settings of the exact alarm permission.
  Future<void> openExactSettings();

  /// Id of the notification that opened the app, once.
  Future<String?> takeOpened();

  /// Hears about notifications tapped while the app is open; null
  /// stops listening.
  void listenOpened(void Function(String id)? handler);
}

/// Platforms without background notices: only the one inside the app.
class NoReminderAlarms implements ProgrammeReminderAlarms {
  /// Creates it.
  const new();

  @override
  bool get worksInBackground => false;

  @override
  Future<void> sync(List<ProgrammeReminder> reminders) async {}

  @override
  Future<Map<String, DateTime>?> pending() async => null;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> shouldAskExact() async => false;

  @override
  Future<void> openExactSettings() async {}

  @override
  Future<String?> takeOpened() async => null;

  @override
  void listenOpened(void Function(String id)? handler) {}
}
