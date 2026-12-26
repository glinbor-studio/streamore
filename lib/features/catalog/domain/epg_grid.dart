import 'package:meta/meta.dart';
import 'package:streamora/features/catalog/domain/epg.dart';

/// [instant] floored to the previous half hour in local time.
///
/// The result is a local [DateTime], so a UTC [instant] is floored by
/// its local wall clock, which is what the guide axis shows.
DateTime epgGridFloor(DateTime instant) {
  final local = instant.toLocal();
  return DateTime(
    local.year,
    local.month,
    local.day,
    local.hour,
    local.minute < 30 ? 0 : 30,
  );
}

/// Start of the guide time axis for [now]: two hours before the
/// floored current half hour, so the recent past stays reachable by
/// scrolling back.
DateTime epgGridOrigin(DateTime now) =>
    epgGridFloor(now).subtract(const Duration(hours: 2));

/// Start of the initially visible window for [now]: half an hour
/// before the floored current half hour, so the now line is visible
/// with a little of the past beside it.
DateTime epgGridInitialStart(DateTime now) =>
    epgGridFloor(now).subtract(const Duration(minutes: 30));

/// Today at 21:00 local time, the «Esta noche» jump target.
///
/// It stays today even when [now] is already past 21:00; the jump
/// then lands at the start of tonight rather than tomorrow night.
DateTime epgTonightStart(DateTime now) {
  final local = now.toLocal();
  return DateTime(local.year, local.month, local.day, 21);
}

/// Tomorrow at 08:00 local time, the «Mañana» jump target.
DateTime epgTomorrowStart(DateTime now) {
  final local = now.toLocal();
  return DateTime(local.year, local.month, local.day + 1, 8);
}

/// Where a programme sits relative to the current instant.
enum EpgProgrammePhase {
  /// Already over.
  past,

  /// Running now.
  current,

  /// Still to come.
  future,
}

/// The phase of [programme] at [now]: [EpgProgrammePhase.current]
/// from its start up to (but not including) its end,
/// [EpgProgrammePhase.past] once it has ended and
/// [EpgProgrammePhase.future] before it starts.
EpgProgrammePhase epgProgrammePhase(EpgProgramme programme, DateTime now) {
  if (programme.isOnAt(now)) return EpgProgrammePhase.current;
  if (!programme.end.isAfter(now)) return EpgProgrammePhase.past;
  return EpgProgrammePhase.future;
}

/// One programme placed on the guide grid, already clipped to the
/// visible window.
@immutable
class EpgGridBlock {
  /// Creates a grid block for [programme].
  const new({
    required this.programme,
    required this.startOffset,
    required this.duration,
    required this.clippedStart,
  });

  /// The programme this block shows.
  final EpgProgramme programme;

  /// Offset of the clipped start from the window start.
  final Duration startOffset;

  /// Visible duration after clipping to the window.
  final Duration duration;

  /// Whether the programme started before its visible start, either
  /// before the window or under the previous programme.
  final bool clippedStart;
}

/// The blocks of [programmes] that overlap the window from
/// [windowStart] to [windowEnd], in start order and clipped to the
/// window.
///
/// Programmes with an invalid duration (end not after start) and
/// exact duplicates are dropped. When programmes overlap each other
/// the first one wins: the next is clipped to start when the
/// previous one ends, or dropped when nothing of it remains. An
/// empty or inverted window yields no blocks. The input list is not
/// modified.
List<EpgGridBlock> epgGridBlocks(
  List<EpgProgramme> programmes, {
  required DateTime windowStart,
  required DateTime windowEnd,
}) {
  if (!windowEnd.isAfter(windowStart)) return const [];

  final seen = <(String, String, DateTime, DateTime, String?)>{};
  final candidates = <(int, EpgProgramme)>[];
  for (var i = 0; i < programmes.length; i++) {
    final programme = programmes[i];
    if (!programme.end.isAfter(programme.start)) continue;
    if (!programme.start.isBefore(windowEnd)) continue;
    if (!programme.end.isAfter(windowStart)) continue;
    final key = (
      programme.channelId,
      programme.title,
      programme.start,
      programme.end,
      programme.description,
    );
    if (!seen.add(key)) continue;
    candidates.add((i, programme));
  }
  // Sort by start, keeping the input order between programmes that
  // start together so the first of them wins the overlap.
  candidates.sort((a, b) {
    final byStart = a.$2.start.compareTo(b.$2.start);
    return byStart != 0 ? byStart : a.$1.compareTo(b.$1);
  });

  final blocks = <EpgGridBlock>[];
  var lastEnd = windowStart;
  for (final (_, programme) in candidates) {
    var start = programme.start;
    if (start.isBefore(lastEnd)) start = lastEnd;
    final end = programme.end.isBefore(windowEnd) ? programme.end : windowEnd;
    if (!end.isAfter(start)) continue;
    blocks.add(
      EpgGridBlock(
        programme: programme,
        startOffset: start.difference(windowStart),
        duration: end.difference(start),
        clippedStart: start.isAfter(programme.start),
      ),
    );
    lastEnd = end;
  }
  return blocks;
}

const _weekdayNames = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];

const _monthNames = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

/// Day heading for [instant] relative to [now], in Spanish and local
/// time: «Hoy · viernes 25 dic» for today, «Mañana · sábado 26 dic»
/// for tomorrow and «viernes 25 dic» for any other day.
String epgGridDayLabel(DateTime instant, DateTime now) {
  final local = instant.toLocal();
  final today = now.toLocal();
  final label =
      '${_weekdayNames[local.weekday - 1]} ${local.day} '
      '${_monthNames[local.month - 1]}';
  // Compare calendar days in UTC so a daylight-saving day of 23 or
  // 25 hours still counts as exactly one day.
  final dayDifference = DateTime.utc(
    local.year,
    local.month,
    local.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  return switch (dayDifference) {
    0 => 'Hoy · $label',
    1 => 'Mañana · $label',
    _ => label,
  };
}

/// Short Spanish duration label: «45 min», «1 h» or «1 h 30 min».
///
/// Sub-minute remainders are truncated and a negative duration reads
/// as «0 min».
String epgDurationLabel(Duration duration) {
  final totalMinutes = duration.isNegative ? 0 : duration.inMinutes;
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (hours == 0) return '$minutes min';
  if (minutes == 0) return '$hours h';
  return '$hours h $minutes min';
}

/// Local time of [instant], like «21:05».
String epgClock(DateTime instant) {
  final local = instant.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}
