import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/app/session_cleanup.dart';
import 'package:streamora/app/watched.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/credential_store.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/domain/m3u_source.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/prefs_channel_prefs_repository.dart';
import 'package:streamora/features/catalog/data/prefs_hidden_live_categories_repository.dart';
import 'package:streamora/features/catalog/domain/channel_prefs.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/downloads/domain/download_item.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/library/domain/library_repository.dart';
import 'package:streamora/features/library/domain/library_sort.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/domain/watched_repository.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';

import '../features/auth/fakes.dart';
import 'download_fakes.dart';

class _ThrowingStore implements CredentialStore {
  @override
  Future<Credentials?> read() async => null;

  @override
  Future<void> write(Credentials credentials) async {}

  @override
  Future<M3uSource?> readM3u() async => null;

  @override
  Future<void> writeM3u(M3uSource source) async {}

  @override
  Future<void> clear() async => throw StateError('keystore unavailable');
}

class _FakeWatchedRepository implements WatchedRepository {
  final Set<String> _keys = {'episode:1'};
  int clears = 0;

  @override
  Future<Set<String>> all() async => _keys;

  @override
  Future<bool> isWatched(String key) async => _keys.contains(key);

  @override
  Future<void> setWatched(String key, bool watched) async {
    if (watched) {
      _keys.add(key);
    } else {
      _keys.remove(key);
    }
  }

  @override
  Future<void> clear() async {
    clears++;
    _keys.clear();
  }
}

class _FakeLibraryRepository implements LibraryRepository {
  final List<LibraryItem> _items = [
    const LibraryItem(
      key: 'movie:1',
      kind: LibraryKind.movie,
      id: 1,
      folderId: LibraryFolder.movies,
      addedAtMs: 1,
    ),
  ];
  int clears = 0;

  @override
  Future<List<LibraryItem>> all() async => _items;

  @override
  Future<List<LibraryFolder>> folders() async => [
    LibraryFolder.defaultFor(LibraryKind.movie),
    LibraryFolder.defaultFor(LibraryKind.series),
  ];

  @override
  Future<bool> contains(String key) async =>
      _items.any((item) => item.key == key);

  @override
  Future<void> add(LibraryItem item) async => _items.add(item);

  @override
  Future<void> remove(String key) async =>
      _items.removeWhere((item) => item.key == key);

  @override
  Future<void> move(String key, String folderId) async {}

  @override
  Future<void> createFolder(LibraryFolder folder) async {}

  @override
  Future<void> deleteFolder(String folderId) async {}

  @override
  Future<void> renameFolder(String folderId, String name) async {}

  @override
  Future<void> moveFolder(String folderId, int delta) async {}

  @override
  Future<Map<String, LibrarySort>> sorts() async => const {};

  @override
  Future<void> setSort(String folderId, LibrarySort sort) async {}

  @override
  Future<void> clear() async {
    clears++;
    _items.clear();
  }
}

WatchProgress _entry() => const WatchProgress(
  key: 'movie:1',
  kind: PlaybackKind.movie,
  id: 1,
  title: 'T',
  positionMs: 60000,
  durationMs: 600000,
  updatedAtMs: 1,
);

void main() {
  late String? blob;
  late PrefsProgressRepository progress;
  String? channelBlob;
  late PrefsChannelPrefsRepository channels;
  String? hiddenBlob;
  late PrefsHiddenLiveCategoriesRepository hiddenCategories;
  late _FakeWatchedRepository watched;
  late _FakeLibraryRepository library;
  late int cacheClears;
  late FakeDownloads downloads;

  setUp(() async {
    blob = null;
    watched = _FakeWatchedRepository();
    library = _FakeLibraryRepository();
    cacheClears = 0;
    downloads = FakeDownloads();
    await downloads.manager.init();
    await downloads.manager.enqueue(
      const DownloadItem(
        kind: PlaybackKind.movie,
        id: 1,
        title: 'Sintel',
        extension: 'mp4',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    downloads.engine.gates.single.complete();
    await Future<void>.delayed(Duration.zero);
    progress = PrefsProgressRepository(
      reader: () async => blob,
      writer: (v) async => blob = v,
    );
    await progress.save(_entry());
    channelBlob = null;
    channels = PrefsChannelPrefsRepository(
      reader: () async => channelBlob,
      writer: (v) async => channelBlob = v,
    );
    await channels.save(const ChannelPrefs(favorites: [1], recent: [2]));
    hiddenBlob = null;
    hiddenCategories = PrefsHiddenLiveCategoriesRepository(
      reader: () async => hiddenBlob,
      writer: (v) async => hiddenBlob = v,
    );
    await hiddenCategories.save(
      'account',
      const HiddenLiveCategories(ids: {2}),
    );
  });

  ProviderContainer containerWith(CredentialStore store) {
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          XtreamAuthRepository(store: store, checker: (_) async {}),
        ),
        progressRepositoryProvider.overrideWithValue(progress),
        watchedRepositoryProvider.overrideWithValue(watched),
        libraryRepositoryProvider.overrideWithValue(library),
        channelPrefsRepositoryProvider.overrideWithValue(channels),
        hiddenLiveCategoriesRepositoryProvider.overrideWithValue(
          hiddenCategories,
        ),
        downloadManagerProvider.overrideWithValue(downloads.manager),
        imageCacheClearerProvider.overrideWithValue(() async => cacheClears++),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test(
    'sign out removes credentials, progress, library, markers and artwork',
    () async {
      final store = FakeCredentialStore()
        ..stored = const Credentials(
          server: 'http://fake.test',
          username: 'user',
          password: 'pass',
        );
      final container = containerWith(store);
      await container.read(authControllerProvider.future);

      await signOut(container);

      expect(store.stored, isNull);
      expect(await progress.all(), isEmpty);
      expect(await watched.all(), isEmpty);
      expect(watched.clears, 1);
      expect(await library.all(), isEmpty);
      expect(library.clears, 1);
      final prefs = await channels.load();
      expect(prefs.favorites, isEmpty);
      expect(prefs.recent, isEmpty);
      // Hidden categories stay stored per account for the next sign-in.
      expect((await hiddenCategories.load('account')).ids, {2});
      expect(cacheClears, 1);
      expect(downloads.manager.items, isEmpty);
      expect(downloads.storage.files, isEmpty);
      expect(downloads.repository.stored, isEmpty);
      expect(container.read(authControllerProvider).value, isNull);
    },
  );

  test(
    'a failing credential delete aborts the cleanup (fails closed)',
    () async {
      final container = containerWith(_ThrowingStore());
      await container.read(authControllerProvider.future);

      await expectLater(signOut(container), throwsStateError);

      expect(await progress.all(), isNotEmpty);
      expect(await watched.all(), isNotEmpty);
      expect(watched.clears, 0);
      expect(await library.all(), isNotEmpty);
      expect(library.clears, 0);
      expect((await channels.load()).favorites, [1]);
      expect(cacheClears, 0);
      expect(downloads.storage.files, isNotEmpty);
    },
  );
}
