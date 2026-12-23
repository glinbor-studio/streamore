import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:streamora/features/catalog/domain/media.dart';

/// Live categories the user hid from the picker and «Todos los
/// canales», by category id. Hiding cleans up navigation only:
/// favourites, recents and search still find those channels.
@immutable
class HiddenLiveCategories {
  /// Creates the selection.
  const new({this.ids = const {}});

  /// Parses a stored id list, ignoring anything malformed.
  factory fromJson(Object? value) => HiddenLiveCategories(
    ids: {
      if (value is List)
        for (final id in value)
          if (id is int) id,
    },
  );

  /// Hidden category ids.
  final Set<int> ids;

  /// True when nothing is hidden.
  bool get isEmpty => ids.isEmpty;

  /// True when category [id] is hidden.
  bool isHidden(int id) => ids.contains(id);

  /// True when [channel] leaves «Todos los canales»: every category
  /// it belongs to is hidden. A channel in a visible category too,
  /// or with no category at all, always stays.
  bool hidesChannel(LiveChannel channel) =>
      channel.categoryIds.isNotEmpty && channel.categoryIds.every(ids.contains);

  /// [categories] without the hidden ones, in their given order.
  List<MediaCategory> visibleOf(List<MediaCategory> categories) => [
    for (final category in categories)
      if (!ids.contains(category.id)) category,
  ];

  /// Copy with category [id] shown or hidden.
  HiddenLiveCategories withVisibility(int id, {required bool visible}) =>
      HiddenLiveCategories(
        ids: visible ? ({...ids}..remove(id)) : {...ids, id},
      );

  /// Copy keeping only ids that still exist, so categories the
  /// provider dropped do not linger in storage.
  HiddenLiveCategories prunedTo(Iterable<int> existingIds) {
    final existing = existingIds.toSet();
    return HiddenLiveCategories(ids: ids.intersection(existing));
  }

  /// JSON form for storage, sorted so blobs compare equal.
  List<int> toJson() => ids.toList()..sort();

  @override
  bool operator ==(Object other) =>
      other is HiddenLiveCategories &&
      other.ids.length == ids.length &&
      other.ids.containsAll(ids);

  @override
  int get hashCode => Object.hashAllUnordered(ids);
}

/// Account key of the Demo Mode selection.
const demoHiddenLiveCategoriesAccountKey = 'demo';

/// Storage key of one account's hidden categories, derived from its
/// [server] and [username] only: no password, and neither value is
/// kept in clear, so the selection can survive signing out (which
/// wipes the credentials) without leaving the account behind.
String hiddenLiveCategoriesAccountKey({
  required String server,
  required String username,
}) => 'xtream-${_accountHash('$server\n$username')}';

/// Storage key of one M3U playlist's hidden categories, derived from
/// its URL only: the URL can embed credentials, so only its hash is
/// kept, and the selection survives signing out like Xtream's.
String m3uHiddenLiveCategoriesAccountKey(String playlistUrl) =>
    'm3u-${_accountHash(playlistUrl)}';

String _accountHash(String value) {
  // Two FNV-1a 32-bit passes: stable across runs and platforms,
  // unlike String.hashCode. Collisions between one user's own
  // accounts are not a practical concern at this width.
  final bytes = utf8.encode(value);
  final first = _fnv1a32(bytes, 0x811c9dc5);
  final second = _fnv1a32(bytes.reversed, 0x01000193);
  return '${first.toRadixString(16).padLeft(8, '0')}'
      '${second.toRadixString(16).padLeft(8, '0')}';
}

int _fnv1a32(Iterable<int> bytes, int seed) {
  var hash = seed;
  for (final byte in bytes) {
    hash ^= byte;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash;
}

/// Stores the [HiddenLiveCategories] of each account on the device.
///
/// There is deliberately no clear: the selection is kept per account
/// across sign-outs, keyed by [hiddenLiveCategoriesAccountKey].
abstract interface class HiddenLiveCategoriesRepository {
  /// Loads the selection stored for [accountKey] (empty when none).
  Future<HiddenLiveCategories> load(String accountKey);

  /// Saves [hidden] as the selection of [accountKey], keeping the
  /// selections of other accounts.
  Future<void> save(String accountKey, HiddenLiveCategories hidden);
}
