import 'package:meta/meta.dart';

/// The copy of a channel group that last played stably.
///
/// Only ids and the confirmation time are stored, never a playback
/// URL: those carry the account's credentials.
@immutable
class RememberedChannelCopy {
  /// Creates a remembered copy.
  const new({
    required this.groupId,
    required this.copyId,
    required this.confirmedAtMs,
  });

  /// Parses one stored entry, or null when malformed.
  static RememberedChannelCopy? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final groupId = value['groupId'];
    final copyId = value['copyId'];
    final confirmedAtMs = value['confirmedAtMs'];
    if (groupId is! int || copyId is! int || confirmedAtMs is! int) {
      return null;
    }
    return RememberedChannelCopy(
      groupId: groupId,
      copyId: copyId,
      confirmedAtMs: confirmedAtMs,
    );
  }

  /// Id of the channel group (its best copy's id).
  final int groupId;

  /// Id of the copy that played stably.
  final int copyId;

  /// When it was confirmed, milliseconds since epoch.
  final int confirmedAtMs;

  /// JSON form for storage. Never contains a URL.
  Map<String, Object?> toJson() => {
    'groupId': groupId,
    'copyId': copyId,
    'confirmedAtMs': confirmedAtMs,
  };
}

/// The user's favourite live channels, the ones watched lately and
/// the copy of each channel group that last played stably.
@immutable
class ChannelPrefs {
  /// Creates the preferences.
  const new({
    this.favorites = const [],
    this.recent = const [],
    this.rememberedCopies = const [],
  });

  /// Parses stored JSON, ignoring anything malformed.
  factory fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return const ChannelPrefs();
    List<int> ids(Object? list) => [
      if (list is List)
        for (final id in list)
          if (id is int) id,
    ];
    final remembered = <RememberedChannelCopy>[];
    final seenGroups = <int>{};
    if (value['rememberedCopies'] case final List<Object?> list) {
      for (final entry in list) {
        final copy = RememberedChannelCopy.fromJson(entry);
        if (copy != null && seenGroups.add(copy.groupId)) {
          remembered.add(copy);
        }
      }
    }
    return ChannelPrefs(
      favorites: ids(value['favorites']),
      recent: ids(value['recent']).take(maxRecent).toList(),
      rememberedCopies: remembered.take(maxRemembered).toList(),
    );
  }

  /// How many recent channels are kept.
  static const maxRecent = 12;

  /// How many channel groups keep a remembered copy.
  static const maxRemembered = 100;

  /// How long a remembered copy stays valid without reconfirming.
  static const rememberedLifetime = Duration(days: 30);

  /// Favourite channel ids, in the order they were starred.
  final List<int> favorites;

  /// Recently watched channel ids, latest first.
  final List<int> recent;

  /// Remembered copy per channel group, latest confirmed first.
  final List<RememberedChannelCopy> rememberedCopies;

  ChannelPrefs _copy({
    List<int>? favorites,
    List<int>? recent,
    List<RememberedChannelCopy>? rememberedCopies,
    DateTime? now,
  }) => ChannelPrefs(
    favorites: favorites ?? this.favorites,
    recent: recent ?? this.recent,
    // Pruning runs when the memory itself changes; plain favourite
    // or recent edits keep it as stored (reads filter expiry).
    rememberedCopies: rememberedCopies == null && now == null
        ? this.rememberedCopies
        : _pruned(
            rememberedCopies ?? this.rememberedCopies,
            now ?? DateTime.now(),
          ),
  );

  /// [copies] without expired or duplicate groups, newest first and
  /// capped at [maxRemembered].
  static List<RememberedChannelCopy> _pruned(
    List<RememberedChannelCopy> copies,
    DateTime now,
  ) {
    final seenGroups = <int>{};
    final sorted = [...copies]
      ..sort((a, b) => b.confirmedAtMs.compareTo(a.confirmedAtMs));
    return [
      for (final copy in sorted)
        if (_isFresh(copy, now) && seenGroups.add(copy.groupId)) copy,
    ].take(maxRemembered).toList();
  }

  static bool _isFresh(RememberedChannelCopy copy, DateTime now) =>
      now.millisecondsSinceEpoch - copy.confirmedAtMs <=
      rememberedLifetime.inMilliseconds;

  /// Remembered copy id for channel group [groupId] at [now], or
  /// null when there is none or it expired.
  int? rememberedCopyId(int groupId, {DateTime? now}) {
    final at = now ?? DateTime.now();
    for (final copy in rememberedCopies) {
      if (copy.groupId == groupId) {
        return _isFresh(copy, at) ? copy.copyId : null;
      }
    }
    return null;
  }

  /// Remembered copy ids by group id at [now], expired ones out.
  Map<int, int> rememberedCopyIds({DateTime? now}) {
    final at = now ?? DateTime.now();
    return {
      for (final copy in _pruned(rememberedCopies, at))
        copy.groupId: copy.copyId,
    };
  }

  /// Copy with [copyId] remembered for channel group [groupId],
  /// confirmed at [now], replacing any earlier memory of the group.
  ChannelPrefs withRememberedCopy(int groupId, int copyId, {DateTime? now}) {
    final at = now ?? DateTime.now();
    return _copy(
      rememberedCopies: [
        RememberedChannelCopy(
          groupId: groupId,
          copyId: copyId,
          confirmedAtMs: at.millisecondsSinceEpoch,
        ),
        for (final copy in rememberedCopies)
          if (copy.groupId != groupId) copy,
      ],
      now: at,
    );
  }

  /// Copy with the remembered copy of group [groupId] forgotten.
  /// With [copyId], only when the memory still points at that copy,
  /// so a late failure cannot erase a newer confirmation.
  ChannelPrefs withoutRememberedCopy(
    int groupId, {
    int? copyId,
    DateTime? now,
  }) => _copy(
    rememberedCopies: [
      for (final copy in rememberedCopies)
        if (copy.groupId != groupId ||
            (copyId != null && copy.copyId != copyId))
          copy,
    ],
    now: now,
  );

  /// True when channel [id] is a favourite.
  bool isFavorite(int id) => favorites.contains(id);

  /// Copy with channel [id] starred, or unstarred if it already was.
  ChannelPrefs toggleFavorite(int id) => _copy(
    favorites: isFavorite(id)
        ? [
            for (final f in favorites)
              if (f != id) f,
          ]
        : [...favorites, id],
  );

  /// True when any copy in [ids] is a favourite.
  bool isFavoriteGroup(List<int> ids) => ids.any(favorites.contains);

  /// Copy with the channel group [ids] starred, or unstarred when any
  /// copy already was. Starring stores the first id (the best copy), so
  /// the favourite belongs to the channel, not to one copy.
  ChannelPrefs toggleFavoriteGroup(List<int> ids) => _copy(
    favorites: isFavoriteGroup(ids)
        ? [
            for (final f in favorites)
              if (!ids.contains(f)) f,
          ]
        : [...favorites, ids.first],
  );

  /// Copy with channel [id] as the latest watched.
  ChannelPrefs withRecent(int id) => _copy(
    recent: [
      id,
      for (final r in recent)
        if (r != id) r,
    ].take(maxRecent).toList(),
  );

  /// Copy with channel [id] taken out of the recent list.
  ChannelPrefs withoutRecent(int id) => _copy(
    recent: [
      for (final r in recent)
        if (r != id) r,
    ],
  );

  /// Copy with [id] as the latest watched, dropping the other copies
  /// in [ids] so the channel appears once in the recent list.
  ChannelPrefs withRecentGroup(int id, List<int> ids) => _copy(
    recent: [
      id,
      for (final r in recent)
        if (!ids.contains(r)) r,
    ].take(maxRecent).toList(),
  );

  /// Copy with every copy in [ids] taken out of the recent list.
  ChannelPrefs withoutRecentGroup(List<int> ids) => _copy(
    recent: [
      for (final r in recent)
        if (!ids.contains(r)) r,
    ],
  );

  /// Copy with [recent] as the recent list, capped like [withRecent].
  ///
  /// Used to undo a removal, restoring the list as it was.
  ChannelPrefs withRecentList(List<int> recent) =>
      _copy(recent: recent.take(maxRecent).toList());

  /// JSON form for storage. The remembered copies only appear when
  /// there are any, so older stored blobs stay byte-identical.
  Map<String, Object?> toJson() => {
    'favorites': favorites,
    'recent': recent,
    if (rememberedCopies.isNotEmpty)
      'rememberedCopies': [for (final copy in rememberedCopies) copy.toJson()],
  };
}

/// Stores [ChannelPrefs] on the device.
abstract interface class ChannelPrefsRepository {
  /// Loads the stored preferences (empty when none).
  Future<ChannelPrefs> load();

  /// Saves [prefs].
  Future<void> save(ChannelPrefs prefs);

  /// Forgets everything (on sign-out).
  Future<void> clear();
}
