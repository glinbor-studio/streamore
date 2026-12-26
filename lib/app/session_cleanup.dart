import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:streamora/app/composition.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/app/watched.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/catalog/presentation/programme_reminders.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/shared/widgets/artwork_cache.dart';

/// Empties the cached artwork. Override in tests.
final imageCacheClearerProvider = Provider<Future<void> Function()>(
  (ref) => clearArtworkCache,
);

/// Signs out and removes per-account local data.
///
/// Credentials are removed first and any failure there aborts the cleanup
/// (fails closed). Clearing progress, downloads, the saved catalog and
/// artwork is best effort
/// afterwards. The hidden live categories are kept on purpose: they are
/// stored per account (key derived from server+username, no password)
/// so the same account finds its selection when it signs back in.
/// Takes a container because the calling widget is gone once the session ends.
Future<void> signOut(ProviderContainer container) async {
  await container.read(authControllerProvider.notifier).logout();
  try {
    await container.read(progressRepositoryProvider).clear();
  } on Object {
    // Best effort: credentials are already gone.
  }
  try {
    await container.read(watchedRepositoryProvider).clear();
  } on Object {
    // Best effort: credentials are already gone.
  }
  try {
    await container.read(libraryRepositoryProvider).clear();
  } on Object {
    // Best effort: credentials are already gone.
  }
  try {
    await container.read(channelPrefsRepositoryProvider).clear();
  } on Object {
    // Best effort: credentials are already gone.
  }
  try {
    await container.read(programmeRemindersProvider.notifier).clear();
  } on Object {
    // Best effort: credentials are already gone.
  }
  try {
    await container.read(downloadManagerProvider).clear();
  } on Object {
    // Best effort: credentials are already gone.
  }
  try {
    await container.read(imageCacheClearerProvider)();
  } on Object {
    // Best effort.
  }
  container
    ..invalidate(continueWatchingProvider)
    ..invalidate(watchedKeysProvider)
    ..invalidate(libraryStateProvider)
    ..invalidate(channelPrefsProvider)
    ..invalidate(programmeRemindersProvider)
    // Reload under the next account's key; the stored selection of
    // this account stays for when it signs back in.
    ..invalidate(hiddenLiveCategoriesProvider)
    ..invalidate(downloadsProvider);
  try {
    await container.read(catalogSnapshotsProvider).clear();
  } on Object {
    // Best effort: credentials are already gone.
  }
}
