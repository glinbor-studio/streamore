import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:streamora/app/backup_store.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/app/watched.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';

/// Reads and replaces the stored data. Override in tests.
final backupStoreProvider = Provider<BackupStore>((ref) => const BackupStore());

/// Shows the data of [backupStoreProvider] after replacing it.
void reloadLocalData(WidgetRef ref) => ref
  ..invalidate(continueWatchingProvider)
  ..invalidate(watchedKeysProvider)
  ..invalidate(libraryStateProvider)
  ..invalidate(channelPrefsProvider)
  ..invalidate(hiddenLiveCategoriesProvider)
  ..invalidate(videoFitProvider);
