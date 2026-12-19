import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/app/watched.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/shared/widgets/artwork_cache.dart';

/// Empties the cached artwork. Override in tests.
final imageCacheClearerProvider = Provider<Future<void> Function()>(
  (ref) => clearArtworkCache,
);

/// Signs out and removes per-account local data.
///
/// Credentials are removed first and any failure there aborts the cleanup
/// (fails closed). Clearing progress, downloads and artwork is best effort
/// afterwards.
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
    ..invalidate(downloadsProvider);
}
