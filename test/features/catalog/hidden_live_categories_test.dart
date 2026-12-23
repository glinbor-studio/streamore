import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/data/prefs_hidden_live_categories_repository.dart';
import 'package:streamora/features/catalog/domain/catalog_query.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';

LiveChannel _channel(int id, String title, {List<int> categories = const []}) =>
    LiveChannel(
      id: id,
      title: title,
      categoryId: categories.firstOrNull,
      categoryIds: categories,
    );

void main() {
  group('HiddenLiveCategories', () {
    test('a channel hides only when every category is hidden', () {
      const hidden = HiddenLiveCategories(ids: {4});
      final multi = _channel(1, 'Gol Mundo', categories: [2, 4]);
      final single = _channel(2, 'Mundo', categories: [4]);
      final uncategorized = _channel(3, 'Libre');

      expect(hidden.hidesChannel(multi), isFalse);
      expect(hidden.hidesChannel(single), isTrue);
      expect(hidden.hidesChannel(uncategorized), isFalse);
      expect(
        const HiddenLiveCategories(ids: {2, 4}).hidesChannel(multi),
        isTrue,
      );
    });

    test('visibility toggles, pruning and visible categories', () {
      const categories = [
        MediaCategory(id: 1, name: 'Noticias'),
        MediaCategory(id: 2, name: 'Deportes'),
        MediaCategory(id: 3, name: 'Cine'),
      ];
      final hidden = const HiddenLiveCategories()
          .withVisibility(2, visible: false)
          .withVisibility(99, visible: false);

      expect(hidden.ids, {2, 99});
      expect(hidden.visibleOf(categories).map((c) => c.id), [1, 3]);
      expect(hidden.prunedTo([1, 2, 3]).ids, {2});
      expect(hidden.withVisibility(2, visible: true).ids, {99});
    });

    test('json round trip ignores malformed values', () {
      const hidden = HiddenLiveCategories(ids: {3, 1});

      expect(hidden.toJson(), [1, 3]);
      expect(HiddenLiveCategories.fromJson(const [3, 'x', 1]).ids, {1, 3});
      expect(HiddenLiveCategories.fromJson('nope').ids, isEmpty);
      expect(HiddenLiveCategories.fromJson(null).ids, isEmpty);
    });

    test('the account key derives from server and user only', () {
      final key = hiddenLiveCategoriesAccountKey(
        server: 'http://fake.test',
        username: 'user',
      );

      expect(
        key,
        hiddenLiveCategoriesAccountKey(
          server: 'http://fake.test',
          username: 'user',
        ),
      );
      expect(
        key,
        isNot(
          hiddenLiveCategoriesAccountKey(
            server: 'http://fake.test',
            username: 'other',
          ),
        ),
      );
      expect(key, isNot(contains('fake.test')));
      expect(key, isNot(contains('user')));
    });
  });

  group('PrefsHiddenLiveCategoriesRepository', () {
    test('keeps one selection per account', () async {
      String? blob;
      final repo = PrefsHiddenLiveCategoriesRepository(
        reader: () async => blob,
        writer: (value) async => blob = value,
      );

      await repo.save('a', const HiddenLiveCategories(ids: {2}));
      await repo.save('b', const HiddenLiveCategories(ids: {3}));

      expect((await repo.load('a')).ids, {2});
      expect((await repo.load('b')).ids, {3});
      expect((await repo.load('c')).ids, isEmpty);

      await repo.save('a', const HiddenLiveCategories());
      expect((await repo.load('a')).ids, isEmpty);
      expect((await repo.load('b')).ids, {3});
    });

    test('a malformed blob loads as nothing hidden', () async {
      final repo = PrefsHiddenLiveCategoriesRepository(
        reader: () async => '{broken',
        writer: (_) async {},
      );

      expect((await repo.load('a')).ids, isEmpty);
    });
  });

  group('filterLiveChannels', () {
    final channels = [
      _channel(1, 'Canal 24', categories: [1]),
      _channel(2, 'Gol TV', categories: [2]),
      _channel(3, 'Cine Clásico', categories: [3]),
      _channel(4, 'Gol Mundo', categories: [2, 4]),
      _channel(5, 'Libre'),
    ];
    const hidden = HiddenLiveCategories(ids: {3, 4});

    test('Todos los canales drops channels of hidden categories', () {
      final result = filterLiveChannels(channels, const CatalogQuery(), hidden);

      expect(result.map((c) => c.id), [1, 2, 4, 5]);
    });

    test('search still finds channels of hidden categories', () {
      final result = filterLiveChannels(
        channels,
        const CatalogQuery(text: 'cine'),
        hidden,
      );

      expect(result.map((c) => c.id), [3]);
    });

    test('a selected category matches every category of a channel', () {
      final result = filterLiveChannels(
        channels,
        const CatalogQuery(categoryId: 4),
        const HiddenLiveCategories(),
      );

      expect(result.map((c) => c.id), [4]);
    });

    test('a hidden selection falls back to Todas', () {
      final result = filterLiveChannels(
        channels,
        const CatalogQuery(categoryId: 3),
        hidden,
      );

      expect(result.map((c) => c.id), [1, 2, 4, 5]);
      expect(
        effectiveLiveQuery(
          const CatalogQuery(categoryId: 3),
          hidden,
        ).categoryId,
        isNull,
      );
    });
  });

  group('hiddenLiveCategoriesProvider', () {
    test('prunes stale ids and persists toggles per account', () async {
      String? blob = '{"demo":[2,99],"other":[3]}';
      final repo = PrefsHiddenLiveCategoriesRepository(
        reader: () async => blob,
        writer: (value) async => blob = value,
      );
      final container = ProviderContainer(
        overrides: [
          liveCategoriesProvider.overrideWith(
            (ref) async => const [
              MediaCategory(id: 1, name: 'Noticias'),
              MediaCategory(id: 2, name: 'Deportes'),
              MediaCategory(id: 3, name: 'Cine'),
            ],
          ),
          hiddenLiveCategoriesRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(hiddenLiveCategoriesProvider.future);
      // The category list arriving prunes the stale id 99.
      await container.read(liveCategoriesProvider.future);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(hiddenLiveCategoriesProvider).value?.ids, {2});
      expect((await repo.load('demo')).ids, {2});
      expect((await repo.load('other')).ids, {3});

      final notifier = container.read(hiddenLiveCategoriesProvider.notifier);
      await notifier.setVisible(3, visible: false);
      expect((await repo.load('demo')).ids, {2, 3});

      await notifier.showAll();
      expect((await repo.load('demo')).ids, isEmpty);
      expect((await repo.load('other')).ids, {3});
    });
  });
}
