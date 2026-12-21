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
