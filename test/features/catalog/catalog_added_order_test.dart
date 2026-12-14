import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';

/// Same loader as the other catalog tests, with dated sections of our own.
class _DatedRepository extends DemoCatalogRepository {
  new()
    : super(
        () =>
            Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
      );

  @override
  Future<List<Movie>> movies() async => [
    Movie(
      id: 1,
      title: 'Added 2020',
      addedAt: DateTime.utc(2020),
      year: '2025',
    ),
    Movie(
      id: 2,
      title: 'Added 2024',
      addedAt: DateTime.utc(2024),
      year: '1999',
    ),
    Movie(id: 3, title: 'No date', year: '2026'),
  ];

  @override
  Future<List<Series>> series() async => [
    Series(
      id: 1,
      title: 'Added 2021',
      addedAt: DateTime.utc(2021),
      year: '2025',
    ),
    Series(
      id: 2,
      title: 'Added 2023',
      addedAt: DateTime.utc(2023),
      year: '1999',
    ),
    Series(id: 3, title: 'No date', year: '2026'),
  ];
}

void main() {
  test(
    'movies and series are ordered by added date, not release year',
    () async {
      final container = ProviderContainer(
        overrides: [
          catalogRepositoryProvider.overrideWithValue(_DatedRepository()),
        ],
      );
      addTearDown(container.dispose);

      final movies = await container.read(moviesProvider.future);
      expect(movies.map((m) => m.title), [
        'Added 2024',
        'Added 2020',
        'No date',
      ]);

      final series = await container.read(seriesListProvider.future);
      expect(series.map((s) => s.title), [
        'Added 2023',
        'Added 2021',
        'No date',
      ]);
    },
  );
}
