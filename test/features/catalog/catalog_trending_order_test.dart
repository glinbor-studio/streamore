import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/catalog_query.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';

final _now = DateTime.utc(2026, 12, 18);

DateTime _daysAgo(int days) => _now.subtract(Duration(days: days));

List<String> _titles(List<Movie> movies) => [for (final m in movies) m.title];

List<Movie> _sort(List<Movie> movies) => sortEntriesByTrend(
  movies,
  now: _now,
  addedAtOf: (m) => m.addedAt,
  ratingOf: (m) => m.rating,
  yearOf: (m) => m.year,
);

/// Demo loader with our own sections, so the provider order can be checked.
class _TrendRepository extends DemoCatalogRepository {
  new()
    : super(
        () =>
            Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
      );

  @override
  Future<List<Movie>> movies() async => [
    Movie(id: 1, title: 'Old upload', addedAt: _daysAgo(400), rating: 9),
    Movie(id: 2, title: 'New and good', addedAt: _daysAgo(2), rating: 8),
    Movie(id: 3, title: 'New and bad', addedAt: _daysAgo(2), rating: 3),
  ];

  @override
  Future<List<Series>> series() async => [
    Series(id: 1, title: 'Stale', addedAt: _daysAgo(300), rating: 9),
    Series(id: 2, title: 'Fresh episode', addedAt: _daysAgo(1), rating: 7),
    // A long-running show that just got an episode is trending, even though
    // it started years ago: re-upload ageing applies to movies only.
    Series(
      id: 3,
      title: 'Long running',
      addedAt: _daysAgo(1),
      year: '2018',
      rating: 7,
    ),
  ];
}

void main() {
  group('sortEntriesByTrend', () {
    test('recent additions come before old ones', () {
      final sorted = _sort([
        Movie(id: 1, title: 'Last year', addedAt: _daysAgo(365), rating: 7),
        Movie(id: 2, title: 'This week', addedAt: _daysAgo(3), rating: 7),
        Movie(id: 3, title: 'Last month', addedAt: _daysAgo(30), rating: 7),
      ]);
      expect(_titles(sorted), ['This week', 'Last month', 'Last year']);
    });

    test('among equally recent titles, the better rated goes first', () {
      final sorted = _sort([
        Movie(id: 1, title: 'Rated 5', addedAt: _daysAgo(5), rating: 5),
        Movie(id: 2, title: 'Rated 8', addedAt: _daysAgo(5), rating: 8),
      ]);
      expect(_titles(sorted), ['Rated 8', 'Rated 5']);
    });

    test('a well rated title can pass a slightly newer weak one', () {
      final sorted = _sort([
        Movie(id: 1, title: 'Weak today', addedAt: _daysAgo(0), rating: 3),
        Movie(
          id: 2,
          title: 'Strong last week',
          addedAt: _daysAgo(7),
          rating: 8,
        ),
      ]);
      expect(_titles(sorted), ['Strong last week', 'Weak today']);
    });

    test('an old film uploaded recently does not count as new', () {
      final sorted = _sort([
        Movie(
          id: 1,
          title: 'Classic reupload',
          addedAt: _daysAgo(1),
          year: '1999',
          rating: 9,
        ),
        Movie(
          id: 2,
          title: 'Current release',
          addedAt: _daysAgo(20),
          year: '2026',
          rating: 6,
        ),
      ]);
      expect(_titles(sorted), ['Current release', 'Classic reupload']);
    });

    test('titles without a rating rank as average', () {
      final sorted = _sort([
        Movie(id: 1, title: 'Rated 3', addedAt: _daysAgo(5), rating: 3),
        Movie(id: 2, title: 'Unrated', addedAt: _daysAgo(5)),
        Movie(id: 3, title: 'Rated 8', addedAt: _daysAgo(5), rating: 8),
      ]);
      expect(_titles(sorted), ['Rated 8', 'Unrated', 'Rated 3']);
    });

    test('the release year stands in when there is no added date', () {
      final sorted = _sort([
        Movie(id: 1, title: 'No date, 2010', year: '2010', rating: 7),
        Movie(id: 2, title: 'No date, 2026', year: '2026', rating: 7),
        Movie(id: 3, title: 'Nothing', rating: 7),
      ]);
      expect(_titles(sorted), ['No date, 2026', 'No date, 2010', 'Nothing']);
    });

    test('ties fall back to the title and the input is not modified', () {
      final input = [
        Movie(id: 1, title: 'Beta', addedAt: _daysAgo(4), rating: 6),
        Movie(id: 2, title: 'Álpha', addedAt: _daysAgo(4), rating: 6),
      ];
      expect(_titles(_sort(input)), ['Álpha', 'Beta']);
      expect(_titles(input), ['Beta', 'Álpha']);
    });
  });

  test('movies and series are ordered by trend by default', () async {
    final container = ProviderContainer(
      overrides: [
        catalogRepositoryProvider.overrideWithValue(_TrendRepository()),
        catalogClockProvider.overrideWithValue(() => _now),
      ],
    );
    addTearDown(container.dispose);

    final movies = await container.read(moviesProvider.future);
    expect(_titles(movies), ['New and good', 'New and bad', 'Old upload']);

    final series = await container.read(seriesListProvider.future);
    expect(series.map((s) => s.title), [
      'Fresh episode',
      'Long running',
      'Stale',
    ]);
  });
}
