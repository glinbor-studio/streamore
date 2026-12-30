import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/app/backup.dart';
import 'package:streamora/app/backup_store.dart';
import 'package:streamora/features/catalog/domain/channel_prefs.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/library/domain/library_sort.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/domain/video_fit.dart';

const _account = 'xtream-1';

WatchProgress _progress(int id, {int at = 1, int position = 60000}) =>
    WatchProgress(
      key: 'movie:$id',
      kind: PlaybackKind.movie,
      id: id,
      title: 'Movie $id',
      positionMs: position,
      durationMs: 600000,
      updatedAtMs: at,
    );

LibraryItem _item(int id, {String folder = LibraryFolder.movies, int at = 1}) =>
    LibraryItem(
      key: 'movie:$id',
      kind: LibraryKind.movie,
      id: id,
      folderId: folder,
      addedAtMs: at,
    );

final _full = BackupData(
  progress: [_progress(1, at: 5)],
  watched: const {'movie:2', 'episode:3'},
  folders: const [LibraryFolder(id: 'f1', name: 'Verano')],
  items: [
    _item(1, folder: 'f1'),
    _item(4),
  ],
  sorts: const {'f1': LibrarySort.title},
  channels: const ChannelPrefs(
    favorites: [10, 11],
    recent: [11],
    rememberedCopies: [
      RememberedChannelCopy(groupId: 10, copyId: 12, confirmedAtMs: 7),
    ],
  ),
  hidden: const HiddenLiveCategories(ids: {20}),
  videoFit: VideoFitMode.fit,
);

Uint8List _file(BackupData data) => Backup(
  accountKey: _account,
  createdAt: DateTime.utc(2026, 12, 29, 10),
  data: data,
).encode();

Uint8List _edited(void Function(Map<String, dynamic> json) edit) {
  final json = jsonDecode(utf8.decode(_file(_full))) as Map<String, dynamic>;
  edit(json);
  return Uint8List.fromList(utf8.encode(jsonEncode(json)));
}

Matcher _fails(BackupProblem problem) => throwsA(
  isA<BackupException>().having((e) => e.problem, 'problem', problem),
);

/// The stored blobs of one device.
class _Device {
  final blobs = <String, String>{};

  /// Number of writes that work before one fails; null never fails.
  int? writesLeft;

  late final store = BackupStore(
    reader: (key) async => blobs[key],
    writer: (key, value) async {
      if (writesLeft case final left?) {
        if (left == 0) {
          writesLeft = null;
          throw StateError('disk full');
        }
        writesLeft = left - 1;
      }
      if (value == null) {
        blobs.remove(key);
      } else {
        blobs[key] = value;
      }
    },
  );
}

/// What a file holding [data] would contain, to compare contents.
String _json(BackupData data) => utf8.decode(_file(data));

void main() {
  test('a copy made on one device is recovered on another', () async {
    final from = _Device();
    await from.store.restore(_full, _account);
    final file = _file(await from.store.load(_account));

    final to = _Device();
    final backup = Backup.decode(file);
    expect(backup.accountKey, _account);
    expect(backup.createdAt, DateTime.utc(2026, 12, 29, 10));
    await to.store.restore(
      (await to.store.load(_account)).mergedWith(backup.data),
      _account,
    );

    final restored = await to.store.load(_account);
    expect(restored.progress.single.key, 'movie:1');
    expect(restored.watched, {'movie:2', 'episode:3'});
    expect(restored.folders.single.name, 'Verano');
    expect(restored.items.first.folderId, 'f1');
    expect(restored.sorts, {'f1': LibrarySort.title});
    expect(restored.channels.favorites, [10, 11]);
    expect(restored.hidden.ids, {20});
  });

  group('combining', () {
    test('keeps the latest progress of each title', () {
      final merged = BackupData(progress: [_progress(1, at: 9), _progress(2)])
          .mergedWith(
            BackupData(
              progress: [
                _progress(1, at: 5, position: 1),
                _progress(2, at: 8, position: 2),
                _progress(3, at: 7),
              ],
            ),
          );
      expect(
        [for (final p in merged.progress) (p.id, p.updatedAtMs)],
        [(1, 9), (2, 8), (3, 7)],
      );
    });

    test('does not bring back a title finished since the copy', () {
      final merged = const BackupData(watched: {'movie:1'})
          .mergedWith(BackupData(progress: [_progress(1)]));
      expect(merged.progress, isEmpty);
    });

    test('joins the rest without touching what is already here', () {
      final merged = BackupData(
        watched: const {'movie:9'},
        folders: const [LibraryFolder(id: 'f1', name: 'Mi nombre')],
        items: [_item(1), _item(8)],
        channels: const ChannelPrefs(favorites: [11, 30], recent: [30]),
        hidden: const HiddenLiveCategories(ids: {21}),
        videoFit: VideoFitMode.fill,
      ).mergedWith(_full);
      expect(merged.watched, {'movie:9', 'movie:2', 'episode:3'});
      expect(merged.folders.single.name, 'Mi nombre');
      expect(
        {for (final i in merged.items) i.id: i.folderId},
        {1: LibraryFolder.movies, 8: LibraryFolder.movies, 4: 'movies'},
      );
      expect(merged.channels.favorites, [11, 30, 10]);
      expect(merged.channels.recent, [30, 11]);
      expect(merged.hidden.ids, {20, 21});
      expect(merged.videoFit, VideoFitMode.fill);
    });

    test('twice gives the same result as once', () {
      final current = BackupData(
        progress: [for (var i = 100; i < 125; i++) _progress(i, at: i)],
        watched: const {'movie:1'},
        items: [_item(8)],
      );
      final copy = BackupData(
        progress: [for (var i = 110; i < 140; i++) _progress(i, at: i + 5)],
        watched: const {'movie:2', 'movie:130'},
        folders: _full.folders,
        items: _full.items,
        sorts: _full.sorts,
        channels: _full.channels,
        hidden: _full.hidden,
      );
      final once = current.mergedWith(copy);
      expect(_json(once.mergedWith(copy)), _json(once));
    });
  });

  group('syncing two devices', () {
    void expectBoth(BackupData a, BackupData b, Object progress) {
      for (final joined in [a.syncedWith(b), b.syncedWith(a)]) {
        expect([for (final p in joined.progress) p.id], progress);
      }
    }

    test('joins everything, whichever starts', () {
      final a = BackupData(
        progress: [_progress(1, at: 9, position: 5), _progress(5)],
        watched: const {'movie:7'},
        items: [_item(1)],
        channels: const ChannelPrefs(favorites: [30]),
        hidden: const HiddenLiveCategories(ids: {21}),
        videoFit: VideoFitMode.fill,
      );
      expectBoth(a, _full, [1, 5]);
      final joined = a.syncedWith(_full);
      expect(joined.progress.first.updatedAtMs, 9);
      expect(joined.watched, {'movie:7', 'movie:2', 'episode:3'});
      expect({for (final item in joined.items) item.id}, {1, 4});
      expect(joined.folders.single.name, 'Verano');
      expect(joined.channels.favorites, [30, 10, 11]);
      expect(joined.hidden.ids, {20, 21});
      // Each screen keeps its own.
      expect(joined.videoFit, isNull);
    });

    test('a title finished on one is not left halfway', () {
      expectBoth(
        BackupData(progress: [_progress(1)]),
        const BackupData(watched: {'movie:1'}),
        isEmpty,
      );
    });

    test('a title being watched again on one is kept', () {
      expectBoth(
        BackupData(progress: [_progress(1)], watched: const {'movie:1'}),
        const BackupData(watched: {'movie:1'}),
        [1],
      );
    });

    test('again changes nothing', () {
      final other = BackupData(
        progress: [_progress(2, at: 3), _progress(6, at: 4)],
        watched: const {'movie:1', 'movie:6'},
        items: [_item(8)],
      );
      final joined = _full.syncedWith(other);
      expect(_json(joined.syncedWith(joined)), _json(joined));
    });
  });

  group('a file is rejected when', () {
    test('it is not a copy or is cut short', () {
      final file = _file(_full);
      expect(
        () => Backup.decode(Uint8List.fromList([0, 159, 146, 150])),
        _fails(BackupProblem.damaged),
      );
      expect(
        () => Backup.decode(Uint8List.sublistView(file, 0, file.length - 9)),
        _fails(BackupProblem.damaged),
      );
      expect(
        () => Backup.decode(Uint8List.fromList(utf8.encode('{"version":1}'))),
        _fails(BackupProblem.damaged),
      );
    });

    test('one entry is malformed', () {
      Map<String, dynamic> data(Map<String, dynamic> json) =>
          json['data'] as Map<String, dynamic>;
      final edits = <void Function(Map<String, dynamic>)>[
        (json) => data(json).remove('watched'),
        (json) => (data(json)['watched'] as List).add('http://x/user/pass'),
        (json) => ((data(json)['progress'] as List).first as Map)['id'] = 'a',
        (json) => ((data(json)['progress'] as List).first as Map)['id'] = 77,
        (json) => ((data(json)['library'] as Map)['items'] as List).add(3),
        (json) => (data(json)['hiddenCategories'] as List).add('x'),
        (json) => json['createdAt'] = 'yesterday',
      ];
      for (final (i, edit) in edits.indexed) {
        expect(
          () => Backup.decode(_edited(edit)),
          _fails(BackupProblem.damaged),
          reason: 'edit $i',
        );
      }
    });

    test('it comes from a newer version', () {
      expect(
        () => Backup.decode(_edited((json) => json['version'] = 2)),
        _fails(BackupProblem.newerVersion),
      );
    });

    test('it is too large', () {
      expect(
        () => Backup.decode(Uint8List(maxBackupBytes + 1)),
        _fails(BackupProblem.tooLarge),
      );
    });
  });

  test('a failed write leaves everything as it was', () async {
    final device = _Device();
    await device.store.restore(
      BackupData(progress: [_progress(50)], watched: const {'movie:51'}),
      _account,
    );
    final before = {...device.blobs};
    for (var writes = 0; writes < 6; writes++) {
      device.writesLeft = writes;
      await expectLater(
        device.store.restore(_full, _account),
        throwsStateError,
      );
      expect(device.blobs, before, reason: 'after $writes writes');
    }
  });

  test('the hidden categories of other accounts stay', () async {
    final device = _Device();
    await device.store.restore(
      const BackupData(hidden: HiddenLiveCategories(ids: {1})),
      'xtream-other',
    );
    await device.store.restore(_full, _account);
    expect((await device.store.load('xtream-other')).hidden.ids, {1});
    expect((await device.store.load(_account)).hidden.ids, {20});
  });
}
