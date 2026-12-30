import 'dart:convert';
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:streamora/features/catalog/domain/channel_prefs.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/library/domain/library_sort.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/domain/resume_policy.dart';
import 'package:streamora/features/player/domain/video_fit.dart';

/// Version of the file format this app writes and the latest it reads.
const backupVersion = 1;

/// Largest file accepted. A copy with every list full is well under it.
const int maxBackupBytes = 5 * 1024 * 1024;

/// Why a file cannot be restored.
enum BackupProblem {
  /// Not a copy, cut short or with malformed entries.
  damaged,

  /// Over [maxBackupBytes].
  tooLarge,

  /// Written by a later version of the app.
  newerVersion,
}

/// Thrown when a file cannot be restored. Nothing has been changed.
class BackupException implements Exception {
  /// Creates the exception.
  const new(this.problem);

  /// What is wrong with the file.
  final BackupProblem problem;

  @override
  String toString() => 'BackupException(${problem.name})';
}

/// The local data of one account that a copy holds.
@immutable
class BackupData {
  /// Creates the data.
  const new({
    this.progress = const [],
    this.watched = const {},
    this.folders = const [],
    this.items = const [],
    this.sorts = const {},
    this.channels = const ChannelPrefs(),
    this.hidden = const HiddenLiveCategories(),
    this.videoFit,
  });

  /// Parses the `data` block of a file. Throws on anything malformed, so a
  /// damaged file is never restored in part.
  factory fromJson(Map<String, dynamic> json) {
    final library = json['library'] as Map<String, dynamic>;
    return BackupData(
      progress: [
        for (final entry in json['progress'] as List<dynamic>)
          _checkedProgress(entry as Map<String, dynamic>),
      ],
      watched: {
        for (final key in json['watched'] as List<dynamic>)
          if (_watchedKey.hasMatch(key as String))
            key
          else
            throw const FormatException('watched key'),
      },
      folders: [
        for (final folder in library['folders'] as List<dynamic>)
          LibraryFolder.fromJson(folder) ??
              (throw const FormatException('folder')),
      ],
      items: [
        for (final item in library['items'] as List<dynamic>)
          _checkedItem(item),
      ],
      sorts: {
        for (final MapEntry(:key, :value)
            in (library['sorts'] as Map<String, dynamic>).entries)
          key: LibrarySort.fromKey(value),
      },
      channels: ChannelPrefs.fromJson(json['channels'] as Map<String, dynamic>),
      hidden: HiddenLiveCategories(
        ids: {
          for (final id in json['hiddenCategories'] as List<dynamic>) id as int,
        },
      ),
      videoFit: json['videoFit'] == null
          ? null
          : VideoFitMode.values.byName(json['videoFit'] as String),
    );
  }

  static final _watchedKey = RegExp(r'^(movie|episode):-?\d+$');

  static WatchProgress _checkedProgress(Map<String, dynamic> json) {
    final entry = WatchProgress.fromJson(json);
    if (entry.kind == PlaybackKind.live ||
        entry.key != '${entry.kind.name}:${entry.id}') {
      throw const FormatException('progress key');
    }
    return entry;
  }

  static LibraryItem _checkedItem(Object? json) {
    final item = LibraryItem.fromJson(json);
    if (item == null || item.key != LibraryItem.keyFor(item.kind, item.id)) {
      throw const FormatException('library item');
    }
    return item;
  }

  /// Titles in progress.
  final List<WatchProgress> progress;

  /// Watched markers.
  final Set<String> watched;

  /// Folders the user created.
  final List<LibraryFolder> folders;

  /// Saved movies and series.
  final List<LibraryItem> items;

  /// Order chosen per folder.
  final Map<String, LibrarySort> sorts;

  /// Favourite and recent channels.
  final ChannelPrefs channels;

  /// Hidden live categories.
  final HiddenLiveCategories hidden;

  /// Video fit, or null when it was never chosen.
  final VideoFitMode? videoFit;

  /// This data plus [copy], whose entries only add to what is here: the
  /// latest progress of each title wins and everything else is joined.
  /// Doing it twice gives the same result as once.
  BackupData mergedWith(BackupData copy) => _joined(
    copy,
    // Watched here and not in progress: it was finished after the copy.
    [
      for (final entry in copy.progress)
        if (!watched.contains(entry.key) || _inProgress(entry.key)) entry,
    ],
    videoFit,
  );

  /// What this device and [other] should both hold after a sync. Without a
  /// video fit: each screen keeps its own.
  BackupData syncedWith(BackupData other) => BackupData(
    progress: _unfinishedIn(other),
    watched: watched,
    folders: folders,
    items: items,
    sorts: sorts,
    channels: channels,
    hidden: hidden,
  )._joined(other, other._unfinishedIn(this), null);

  bool _inProgress(String key) => progress.any((entry) => entry.key == key);

  /// The titles in progress here, without those only [other] has finished.
  /// One marked as watched on both is being watched again, so it stays.
  List<WatchProgress> _unfinishedIn(BackupData other) => [
    for (final entry in progress)
      if (watched.contains(entry.key) ||
          !other.watched.contains(entry.key) ||
          other._inProgress(entry.key))
        entry,
  ];

  BackupData _joined(
    BackupData copy,
    List<WatchProgress> copyProgress,
    VideoFitMode? videoFit,
  ) {
    final latest = {for (final entry in progress) entry.key: entry};
    for (final entry in copyProgress) {
      final here = latest[entry.key];
      if (here == null || entry.updatedAtMs > here.updatedAtMs) {
        latest[entry.key] = entry;
      }
    }
    final folderIds = {for (final folder in folders) folder.id};
    final itemKeys = {for (final item in items) item.key};
    final groups = <int, RememberedChannelCopy>{};
    for (final remembered in [
      ...channels.rememberedCopies,
      ...copy.channels.rememberedCopies,
    ]) {
      final here = groups[remembered.groupId];
      if (here == null || remembered.confirmedAtMs > here.confirmedAtMs) {
        groups[remembered.groupId] = remembered;
      }
    }
    return BackupData(
      progress:
          (latest.values.toList()
                ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs)))
              .take(ResumePolicy.maxEntries)
              .toList(),
      watched: {...watched, ...copy.watched},
      folders: [
        ...folders,
        for (final folder in copy.folders)
          if (!folderIds.contains(folder.id)) folder,
      ],
      items: [
        ...items,
        for (final item in copy.items)
          if (!itemKeys.contains(item.key)) item,
      ],
      sorts: {...copy.sorts, ...sorts},
      channels: ChannelPrefs(
        favorites: {...channels.favorites, ...copy.channels.favorites}.toList(),
        recent: {
          ...channels.recent,
          ...copy.channels.recent,
        }.take(ChannelPrefs.maxRecent).toList(),
        rememberedCopies:
            (groups.values.toList()
                  ..sort((a, b) => b.confirmedAtMs.compareTo(a.confirmedAtMs)))
                .take(ChannelPrefs.maxRemembered)
                .toList(),
      ),
      hidden: HiddenLiveCategories(ids: {...hidden.ids, ...copy.hidden.ids}),
      videoFit: videoFit,
    );
  }

  /// The library part, in the shape the app stores it.
  Map<String, Object?> libraryJson() => {
    'folders': [for (final folder in folders) folder.toJson()],
    'items': [for (final item in items) item.toJson()],
    'sorts': {
      for (final MapEntry(:key, :value) in sorts.entries) key: value.key,
    },
  };

  /// JSON form of the `data` block. Never contains a URL or credential.
  Map<String, Object?> toJson() => {
    'progress': [for (final entry in progress) entry.toJson()],
    'watched': watched.toList()..sort(),
    'library': libraryJson(),
    'channels': channels.toJson(),
    'hiddenCategories': hidden.toJson(),
    if (videoFit != null) 'videoFit': videoFit!.name,
  };
}

/// A copy of the local data, as saved in a file.
@immutable
class Backup {
  /// Creates a copy.
  const new({
    required this.accountKey,
    required this.createdAt,
    required this.data,
  });

  /// Reads a file. Throws [BackupException] when it cannot be restored.
  factory decode(Uint8List bytes) {
    if (bytes.length > maxBackupBytes) {
      throw const BackupException(BackupProblem.tooLarge);
    }
    try {
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      if (json['app'] != _app) throw const FormatException('app');
      if (json['version'] as int > backupVersion) {
        throw const BackupException(BackupProblem.newerVersion);
      }
      return Backup(
        accountKey: json['account'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        data: BackupData.fromJson(json['data'] as Map<String, dynamic>),
      );
    } on BackupException {
      rethrow;
    } on Object {
      throw const BackupException(BackupProblem.damaged);
    }
  }

  static const _app = 'streamore';

  /// Account the ids belong to: a hash, with no server, user or password.
  final String accountKey;

  /// When the copy was made.
  final DateTime createdAt;

  /// The copied data.
  final BackupData data;

  /// Bytes of the file.
  Uint8List encode() => utf8.encode(
    jsonEncode({
      'app': _app,
      'version': backupVersion,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'account': accountKey,
      'data': data.toJson(),
    }),
  );
}
