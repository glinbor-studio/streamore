import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/data/file_catalog_snapshots.dart';
import 'package:streamora/features/catalog/domain/cached_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/catalog_repository.dart';
import 'package:streamora/features/catalog/domain/catalog_snapshot.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';

class _Provider implements CatalogRepository {
  Future<List<Movie>> Function() answer = () async => [];

  @override
  Future<List<Movie>> movies() => answer();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryStore implements CatalogSnapshotStore {
  final saved = <CatalogSection, List<Object>>{};
  bool changed = true;

  @override
  Future<List<Object>?> read(CatalogSection section) async => saved[section];

  @override
  Future<bool> write(CatalogSection section, List<Object> items) async {
    saved[section] = items;
    return changed;
  }
}

List<int> _ids(List<Movie> movies) => [for (final m in movies) m.id];

void main() {
  group('FileCatalogSnapshots', () {
    late Directory folder;
    late FileCatalogSnapshots files;

    setUp(() {
      folder = Directory.systemTemp.createTempSync('catalog_snapshots');
      files = FileCatalogSnapshots(folder: () async => folder);
    });

    tearDown(() => folder.deleteSync(recursive: true));

    test('gives back what the catalog needs after a restart', () async {
      final added = DateTime.utc(2026, 12, 25);
      await files.forAccount('a').write(CatalogSection.movies, [
        Movie(
          id: 7,
          title: 'Película',
          posterUrl: 'https://example.com/p.jpg',
          categoryId: 3,
          year: '2024',
          addedAt: added,
          rating: 7,
          extension: 'mkv',
          directUrl: 'https://example.com/user/secret/7.mkv',
        ),
      ]);
      await files.forAccount('a').write(CatalogSection.liveChannels, [
        LiveChannel(
          id: 1,
          title: 'Nova',
          categoryId: 2,
          categoryIds: const [2, 5],
          epgChannelId: 'nova.es',
        ),
      ]);

      final reopened = FileCatalogSnapshots(
        folder: () async => folder,
      ).forAccount('a');
      final movies = await reopened.read(CatalogSection.movies);
      final movie = movies!.single as Movie;
      expect(movie.id, 7);
      expect(movie.title, 'Película');
      expect(movie.posterUrl, 'https://example.com/p.jpg');
      expect(movie.categoryId, 3);
      expect(movie.addedAt, added);
      expect(movie.rating, 7.0);
      expect(movie.extension, 'mkv');
      final channels = await reopened.read(CatalogSection.liveChannels);
      final channel = channels!.single as LiveChannel;
      expect(channel.categoryIds, [2, 5]);
      expect(channel.epgChannelId, 'nova.es');

      // Direct URLs can embed credentials and must not reach the disk.
      final text = folder
          .listSync(recursive: true)
          .whereType<File>()
          .map((f) => f.readAsStringSync())
          .join();
      expect(text, isNot(contains('secret')));
    });

    test('says whether the list changed', () async {
      final store = files.forAccount('a');
      final items = [const MediaCategory(id: 1, name: 'Cine')];
      expect(await store.write(CatalogSection.movieCategories, items), isTrue);
      expect(await store.write(CatalogSection.movieCategories, items), isFalse);
    });

    test('accounts do not share lists', () async {
      await files.forAccount('a').write(CatalogSection.movies, [
        Movie(id: 1, title: 'A'),
      ]);
      expect(await files.forAccount('b').read(CatalogSection.movies), isNull);
    });

    test('after a clear, an old session cannot save again', () async {
      final old = files.forAccount('a');
      await old.write(CatalogSection.movies, [Movie(id: 1, title: 'A')]);
      await files.clear();
      expect(
        await old.write(CatalogSection.movies, [Movie(id: 1, title: 'A')]),
        isFalse,
      );
      expect(await files.forAccount('a').read(CatalogSection.movies), isNull);
    });
  });

  group('CachedCatalogRepository with snapshots', () {
    late _Provider provider;
    late _MemoryStore store;
    late CachedCatalogRepository repo;

    setUp(() {
      provider = _Provider();
      store = _MemoryStore();
      repo = CachedCatalogRepository(provider, snapshots: store);
      addTearDown(repo.dispose);
    });

    test('the first load downloads and saves', () async {
      provider.answer = () async => [Movie(id: 1, title: 'A')];
      expect(_ids(await repo.movies()), [1]);
      await pumpEventQueue();
      expect(store.saved[CatalogSection.movies], hasLength(1));
    });

    test('shows the saved list first and the fresh one after', () async {
      store.saved[CatalogSection.movies] = [Movie(id: 1, title: 'A')];
      final download = Completer<List<Movie>>();
      provider.answer = () => download.future;
      final container = ProviderContainer(
        overrides: [catalogRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      container.listen(moviesProvider, (_, _) {});

      expect(_ids(await container.read(moviesProvider.future)), [1]);
      download.complete([Movie(id: 2, title: 'B')]);
      await pumpEventQueue();
      expect(_ids(container.read(moviesProvider).value!), [2]);
    });

    test('an unchanged list is not announced', () async {
      store
        ..saved[CatalogSection.movies] = [Movie(id: 1, title: 'A')]
        ..changed = false;
      provider.answer = () async => [Movie(id: 1, title: 'A')];
      final announced = <CatalogSection>[];
      repo.refreshes.listen(announced.add);
      await repo.movies();
      await pumpEventQueue();
      expect(announced, isEmpty);
    });

    test('offline or an empty answer keeps the saved list', () async {
      for (final answer in <Future<List<Movie>> Function()>[
        () async => throw StateError('offline'),
        () async => [],
      ]) {
        store.saved[CatalogSection.movies] = [Movie(id: 1, title: 'A')];
        provider.answer = answer;
        final cached = CachedCatalogRepository(provider, snapshots: store);
        addTearDown(cached.dispose);
        expect(_ids(await cached.movies()), [1]);
        await pumpEventQueue();
        expect(_ids(await cached.movies()), [1]);
        expect(store.saved[CatalogSection.movies], hasLength(1));
      }
    });
  });
}
