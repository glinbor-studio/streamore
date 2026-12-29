import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamora/app/backup.dart';
import 'package:streamora/features/catalog/data/prefs_channel_prefs_repository.dart';
import 'package:streamora/features/catalog/data/prefs_hidden_live_categories_repository.dart';
import 'package:streamora/features/library/data/prefs_library_repository.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/data/prefs_video_fit_repository.dart';
import 'package:streamora/features/player/data/prefs_watched_repository.dart';
import 'package:streamora/features/player/domain/video_fit.dart';

Future<String?> _readPrefs(String key) =>
    SharedPreferencesAsync().getString(key);

Future<void> _writePrefs(String key, String? value) => value == null
    ? SharedPreferencesAsync().remove(key)
    : SharedPreferencesAsync().setString(key, value);

/// Reads and replaces the stored data a [Backup] holds.
///
/// Works on the stored values themselves, so a restore that fails halfway
/// can put back exactly what was there.
class BackupStore {
  /// Creates the store; [reader] and [writer] are for tests.
  const new({
    Future<String?> Function(String key) reader = _readPrefs,
    Future<void> Function(String key, String? value) writer = _writePrefs,
  }) : _read = reader,
       _write = writer;

  final Future<String?> Function(String key) _read;
  final Future<void> Function(String key, String? value) _write;

  /// The data stored now for [accountKey].
  Future<BackupData> load(String accountKey) async {
    final library = PrefsLibraryRepository(
      reader: () => _read(libraryPrefsKey),
    );
    final fit = await _read(videoFitPrefsKey);
    return BackupData(
      progress: await PrefsProgressRepository(
        reader: () => _read(progressPrefsKey),
      ).all(),
      watched: await PrefsWatchedRepository(
        reader: () => _read(watchedPrefsKey),
      ).all(),
      folders: [
        for (final folder in await library.folders())
          if (!folder.isDefault) folder,
      ],
      items: await library.all(),
      sorts: await library.sorts(),
      channels: await PrefsChannelPrefsRepository(
        reader: () => _read(channelPrefsKey),
      ).load(),
      hidden: await PrefsHiddenLiveCategoriesRepository(
        reader: () => _read(hiddenLiveCategoriesPrefsKey),
      ).load(accountKey),
      videoFit: VideoFitMode.values.asNameMap()[fit],
    );
  }

  /// Replaces the stored data of [accountKey] with [data].
  ///
  /// All or nothing: when a write fails, the previous values are put back
  /// and the error is thrown.
  Future<void> restore(BackupData data, String accountKey) async {
    final next = await _blobsOf(data, accountKey);
    final previous = {for (final key in next.keys) key: await _read(key)};
    try {
      for (final MapEntry(:key, :value) in next.entries) {
        await _write(key, value);
      }
    } on Object {
      for (final MapEntry(:key, :value) in previous.entries) {
        try {
          await _write(key, value);
        } on Object {
          // Keep going: the other values can still be put back.
        }
      }
      rethrow;
    }
  }

  Future<Map<String, String>> _blobsOf(
    BackupData data,
    String accountKey,
  ) async {
    var hidden = '';
    await PrefsHiddenLiveCategoriesRepository(
      reader: () => _read(hiddenLiveCategoriesPrefsKey),
      writer: (value) async => hidden = value,
    ).save(accountKey, data.hidden);
    return {
      progressPrefsKey: jsonEncode([
        for (final entry in data.progress) entry.toJson(),
      ]),
      watchedPrefsKey: jsonEncode(
        data.watched.take(maxWatchedEntries).toList()..sort(),
      ),
      libraryPrefsKey: jsonEncode(_withinLimits(data).libraryJson()),
      channelPrefsKey: jsonEncode(data.channels.toJson()),
      hiddenLiveCategoriesPrefsKey: hidden,
      if (data.videoFit case final fit?) videoFitPrefsKey: fit.name,
    };
  }

  /// [data] with the library cut to what the app stores, and the items of
  /// folders that are not there in their default folder.
  BackupData _withinLimits(BackupData data) {
    final folders = data.folders.take(maxLibraryFolders).toList();
    final ids = {
      LibraryFolder.movies,
      LibraryFolder.series,
      for (final folder in folders) folder.id,
    };
    return BackupData(
      folders: folders,
      items: [
        for (final item in data.items.take(maxLibraryItems))
          if (ids.contains(item.folderId))
            item
          else
            LibraryItem(
              key: item.key,
              kind: item.kind,
              id: item.id,
              folderId: LibraryFolder.defaultId(item.kind),
              addedAtMs: item.addedAtMs,
            ),
      ],
      sorts: {
        for (final MapEntry(:key, :value) in data.sorts.entries)
          if (ids.contains(key)) key: value,
      },
    );
  }
}
