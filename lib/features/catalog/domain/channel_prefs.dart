import 'package:meta/meta.dart';

/// The user's favourite live channels and the ones watched lately.
@immutable
class ChannelPrefs {
  /// Creates the preferences.
  const new({this.favorites = const [], this.recent = const []});

  /// Parses stored JSON, ignoring anything malformed.
  factory fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return const ChannelPrefs();
    List<int> ids(Object? list) => [
      if (list is List)
        for (final id in list)
          if (id is int) id,
    ];
    return ChannelPrefs(
      favorites: ids(value['favorites']),
      recent: ids(value['recent']).take(maxRecent).toList(),
    );
  }

  /// How many recent channels are kept.
  static const maxRecent = 12;

  /// Favourite channel ids, in the order they were starred.
  final List<int> favorites;

  /// Recently watched channel ids, latest first.
  final List<int> recent;

  /// True when channel [id] is a favourite.
  bool isFavorite(int id) => favorites.contains(id);

  /// Copy with channel [id] starred, or unstarred if it already was.
  ChannelPrefs toggleFavorite(int id) => ChannelPrefs(
    favorites: isFavorite(id)
        ? [
            for (final f in favorites)
              if (f != id) f,
          ]
        : [...favorites, id],
    recent: recent,
  );

  /// True when any copy in [ids] is a favourite.
  bool isFavoriteGroup(List<int> ids) => ids.any(favorites.contains);

  /// Copy with the channel group [ids] starred, or unstarred when any
  /// copy already was. Starring stores the first id (the best copy), so
  /// the favourite belongs to the channel, not to one copy.
  ChannelPrefs toggleFavoriteGroup(List<int> ids) => ChannelPrefs(
    favorites: isFavoriteGroup(ids)
        ? [
            for (final f in favorites)
              if (!ids.contains(f)) f,
          ]
        : [...favorites, ids.first],
    recent: recent,
  );

  /// Copy with channel [id] as the latest watched.
  ChannelPrefs withRecent(int id) => ChannelPrefs(
    favorites: favorites,
    recent: [
      id,
      for (final r in recent)
        if (r != id) r,
    ].take(maxRecent).toList(),
  );

  /// Copy with channel [id] taken out of the recent list.
  ChannelPrefs withoutRecent(int id) => ChannelPrefs(
    favorites: favorites,
    recent: [
      for (final r in recent)
        if (r != id) r,
    ],
  );

  /// Copy with [id] as the latest watched, dropping the other copies
  /// in [ids] so the channel appears once in the recent list.
  ChannelPrefs withRecentGroup(int id, List<int> ids) => ChannelPrefs(
    favorites: favorites,
    recent: [
      id,
      for (final r in recent)
        if (!ids.contains(r)) r,
    ].take(maxRecent).toList(),
  );

  /// Copy with every copy in [ids] taken out of the recent list.
  ChannelPrefs withoutRecentGroup(List<int> ids) => ChannelPrefs(
    favorites: favorites,
    recent: [
      for (final r in recent)
        if (!ids.contains(r)) r,
    ],
  );

  /// Copy with [recent] as the recent list, capped like [withRecent].
  ///
  /// Used to undo a removal, restoring the list as it was.
  ChannelPrefs withRecentList(List<int> recent) => ChannelPrefs(
    favorites: favorites,
    recent: recent.take(maxRecent).toList(),
  );

  /// JSON form for storage.
  Map<String, Object?> toJson() => {'favorites': favorites, 'recent': recent};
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
