import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/catalog_query.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';

final _now = DateTime.utc(2026, 12, 18);

void main() {
  late ProviderContainer container;

  setUp(() async {
    container = ProviderContainer(
      overrides: [
        catalogRepositoryProvider.overrideWithValue(
          DemoCatalogRepository(
            () => Future.syncValue(
              File('assets/demo/demo.json').readAsStringSync(),
            ),
          ),
        ),
        catalogClockProvider.overrideWithValue(() => _now),
      ],
    );
    await Future.wait([
      container.read(liveCategoriesProvider.future),
      container.read(movieCategoriesProvider.future),
      container.read(seriesCategoriesProvider.future),
      container.read(liveChannelsProvider.future),
      container.read(moviesProvider.future),
      container.read(seriesListProvider.future),
    ]);
  });

  tearDown(() => container.dispose());

  test('every section starts unfiltered so search covers everything', () async {
    expect(container.read(liveQueryProvider).categoryId, isNull);
    expect(container.read(movieQueryProvider).categoryId, isNull);
    expect(container.read(seriesQueryProvider).categoryId, isNull);

    final live = container.read(liveChannelsProvider).value!;
    final source = await container
        .read(catalogRepositoryProvider)
        .liveChannels();
    expect(live.map((c) => c.id), source.map((c) => c.id));

    final movies = container.read(moviesProvider).value!;
    expect(
      movies,
      sortEntriesByTrend(
        movies.reversed.toList(),
        now: _now,
        addedAtOf: (m) => m.addedAt,
        ratingOf: (m) => m.rating,
        yearOf: (m) => m.year,
      ),
    );
    final series = container.read(seriesListProvider).value!;
    expect(
      series,
      sortEntriesByTrend(
        series.reversed.toList(),
        now: _now,
        addedAtOf: (s) => s.addedAt,
        ratingOf: (s) => s.rating,
        yearOf: (s) => s.year,
        ageReuploads: false,
      ),
    );
    expect(
      container.read(filteredMoviesProvider).value,
      container.read(moviesProvider).value,
    );
  });

  test('selecting a category filters and tapping it again clears it', () {
    final notifier = container.read(movieQueryProvider.notifier);
    final all = container.read(moviesProvider).value!;

    notifier.selectCategory(3);
    final filtered = container.read(filteredMoviesProvider).value!;
    expect(container.read(movieQueryProvider).categoryId, 3);
    expect(filtered, isNotEmpty);
    expect(filtered.every((m) => m.categoryId == 3), isTrue);

    notifier.selectCategory(3);
    expect(container.read(movieQueryProvider).categoryId, isNull);
    expect(container.read(filteredMoviesProvider).value, all);
  });

  test('category filter is applied on top of the search text', () {
    final notifier = container.read(movieQueryProvider.notifier);
    final target = container.read(moviesProvider).value!.first;
    final categoryId = target.categoryId!;

    notifier.setText(target.title);
    final searched = container.read(filteredMoviesProvider).value!;
    expect(searched.map((m) => m.id), contains(target.id));

    notifier.selectCategory(categoryId);
    final combined = container.read(filteredMoviesProvider).value!;
    expect(combined, isNotEmpty);
    expect(combined.every((m) => m.categoryId == categoryId), isTrue);
    expect(combined.every(searched.contains), isTrue);

    notifier.selectCategory(categoryId);
    expect(container.read(movieQueryProvider).text, target.title);
    expect(container.read(filteredMoviesProvider).value, searched);
  });
}
