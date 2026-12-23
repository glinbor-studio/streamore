import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:streamora/features/catalog/data/prefs_channel_prefs_repository.dart';
import 'package:streamora/features/catalog/domain/channel_prefs.dart';

/// Where favourite and recent channels are stored. Override in tests.
final channelPrefsRepositoryProvider = Provider<ChannelPrefsRepository>(
  (ref) => PrefsChannelPrefsRepository(),
);

/// Favourite and recently watched live channels.
final channelPrefsProvider =
    AsyncNotifierProvider<ChannelPrefsNotifier, ChannelPrefs>(
      ChannelPrefsNotifier.new,
    );

/// Loads and updates [ChannelPrefs].
class ChannelPrefsNotifier extends AsyncNotifier<ChannelPrefs> {
  /// Creates the notifier.
  new();

  ChannelPrefsRepository get _repo => ref.read(channelPrefsRepositoryProvider);

  @override
  Future<ChannelPrefs> build() =>
      ref.watch(channelPrefsRepositoryProvider).load();

  /// Stars or unstars channel [id].
  Future<void> toggleFavorite(int id) =>
      _update((prefs) => prefs.toggleFavorite(id));

  /// Stars or unstars the channel group [ids] as one channel.
  Future<void> toggleFavoriteGroup(List<int> ids) =>
      _update((prefs) => prefs.toggleFavoriteGroup(ids));

  /// Takes channel [id] out of the recent list.
  Future<void> removeRecent(int id) =>
      _update((prefs) => prefs.withoutRecent(id));

  /// Puts [recent] back as the recent list, undoing a removal.
  Future<void> restoreRecent(List<int> recent) =>
      _update((prefs) => prefs.withRecentList(recent));

  /// Records channel [id] as just watched.
  Future<void> markWatched(int id) => _update((prefs) => prefs.withRecent(id));

  /// Records copy [id] of group [ids] as just watched, once per channel.
  Future<void> markWatchedGroup(int id, List<int> ids) =>
      _update((prefs) => prefs.withRecentGroup(id, ids));

  /// Takes every copy in [ids] out of the recent list.
  Future<void> removeRecentGroup(List<int> ids) =>
      _update((prefs) => prefs.withoutRecentGroup(ids));

  /// Remembers copy [copyId] as the stable one for group [groupId].
  Future<void> rememberCopy(int groupId, int copyId) =>
      _update((prefs) => prefs.withRememberedCopy(groupId, copyId));

  /// Forgets the remembered copy of group [groupId] when it is
  /// still [copyId] (it failed, so it is no longer the good one).
  Future<void> forgetCopy(int groupId, int copyId) =>
      _update((prefs) => prefs.withoutRememberedCopy(groupId, copyId: copyId));

  Future<void> _update(ChannelPrefs Function(ChannelPrefs) change) async {
    final next = change(state.value ?? await future);
    state = AsyncData(next);
    await _repo.save(next);
  }
}
