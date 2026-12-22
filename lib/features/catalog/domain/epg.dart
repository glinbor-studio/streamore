import 'package:meta/meta.dart';

/// One programme of the electronic programme guide.
@immutable
class EpgProgramme {
  /// Creates a programme. [start] and [end] are instants (UTC from the
  /// provider); display converts them to local time.
  const new({
    required this.channelId,
    required this.title,
    required this.start,
    required this.end,
    this.description,
  });

  /// Guide channel identifier, matching a channel's `epgChannelId`.
  final String channelId;

  /// Programme title.
  final String title;

  /// Start instant.
  final DateTime start;

  /// End instant.
  final DateTime end;

  /// Synopsis when the guide carries one.
  final String? description;

  /// Whether the programme is running at [now].
  bool isOnAt(DateTime now) => !now.isBefore(start) && now.isBefore(end);

  /// Elapsed fraction at [now], clamped to 0–1.
  double progressAt(DateTime now) {
    final total = end.difference(start).inSeconds;
    if (total <= 0) return 0;
    return (now.difference(start).inSeconds / total).clamp(0.0, 1.0);
  }

  /// Time range in local time, like «20:00–21:00».
  String get rangeLine => '${_clock(start)}–${_clock(end)}';

  /// Card line in local time, like «20:00–21:00 · Telediario».
  String get cardLine => '$rangeLine · $title';

  /// Player line in local time, like «Ahora: Telediario · hasta 21:00».
  String get nowLine => 'Ahora: $title · hasta ${_clock(end)}';

  static String _clock(DateTime instant) {
    final local = instant.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

/// The programme guide, indexed by guide channel id.
///
/// Keys are normalized (trimmed, lowercased) because providers are not
/// consistent about case or stray spaces between the channel list and
/// the XMLTV feed.
@immutable
class EpgGuide {
  /// Creates a guide from programmes grouped by channel id. Each list
  /// is sorted by start.
  new(Map<String, List<EpgProgramme>> byChannelId)
    : _byChannelId = {
        for (final entry in byChannelId.entries)
          if (_key(entry.key) case final key? when key.isNotEmpty)
            key: [...entry.value]..sort((a, b) => a.start.compareTo(b.start)),
      };

  const new _empty() : _byChannelId = const {};

  /// An empty guide: no card shows a programme line.
  static const empty = EpgGuide._empty();

  final Map<String, List<EpgProgramme>> _byChannelId;

  /// Whether the guide carries any programme at all.
  bool get isEmpty => _byChannelId.isEmpty;

  static String? _key(String? id) => id?.trim().toLowerCase();

  /// Programmes of the first of [epgChannelIds] that has any, in start
  /// order. A copy group passes every copy's id, best quality first.
  List<EpgProgramme> programmesFor(Iterable<String?> epgChannelIds) {
    for (final id in epgChannelIds) {
      final programmes = _byChannelId[_key(id)];
      if (programmes != null && programmes.isNotEmpty) return programmes;
    }
    return const [];
  }

  /// The programme running at [now] for the first of [epgChannelIds]
  /// that has one running, or null when the guide has nothing now.
  EpgProgramme? currentFor(Iterable<String?> epgChannelIds, DateTime now) {
    for (final id in epgChannelIds) {
      final programmes = _byChannelId[_key(id)];
      if (programmes == null) continue;
      for (final programme in programmes) {
        if (programme.isOnAt(now)) return programme;
      }
    }
    return null;
  }

  /// Now, next and upcoming for a copy group at [now], in start order.
  ///
  /// The first copy with a programme running wins, so a best copy
  /// whose guide already ended does not hide the running programme of
  /// another copy. With nothing running anywhere, the first copy with
  /// upcoming programmes wins. Past programmes are dropped.
  List<EpgProgramme> scheduleFor(
    Iterable<String?> epgChannelIds,
    DateTime now,
  ) {
    List<EpgProgramme>? upcoming;
    for (final id in epgChannelIds) {
      final programmes = _byChannelId[_key(id)];
      if (programmes == null) continue;
      final schedule = upcomingSchedule(programmes, now);
      if (schedule.isEmpty) continue;
      if (schedule.first.isOnAt(now)) return schedule;
      upcoming ??= schedule;
    }
    return upcoming ?? const [];
  }
}

/// [programmes] from the one running at [now] onwards, in start order;
/// with nothing running, from the next one onwards.
List<EpgProgramme> upcomingSchedule(
  List<EpgProgramme> programmes,
  DateTime now,
) {
  final sorted = [...programmes]..sort((a, b) => a.start.compareTo(b.start));
  return [
    for (final programme in sorted)
      if (programme.end.isAfter(now)) programme,
  ];
}

/// The schedule the player shows for a channel at [now].
///
/// The XMLTV [guide] wins when it has a programme running for one of
/// [epgChannelIds] (every copy, best quality first). When it does not
/// match — no programme running, even if upcoming ones exist — the
/// channel's [shortEpg] (`get_short_epg`) fills in. With nothing
/// running anywhere, whichever source has upcoming programmes shows.
List<EpgProgramme> resolveEpgSchedule({
  required EpgGuide guide,
  required Iterable<String?> epgChannelIds,
  required List<EpgProgramme> shortEpg,
  required DateTime now,
}) {
  final fromGuide = guide.scheduleFor(epgChannelIds, now);
  if (fromGuide.isNotEmpty && fromGuide.first.isOnAt(now)) return fromGuide;
  final fromShort = upcomingSchedule(shortEpg, now);
  if (fromShort.isNotEmpty && fromShort.first.isOnAt(now)) return fromShort;
  return fromGuide.isNotEmpty ? fromGuide : fromShort;
}
