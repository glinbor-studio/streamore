import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:streamora/features/catalog/domain/catalog_query.dart';
import 'package:streamora/features/catalog/domain/catalog_repository.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/trending.dart';
import 'package:streamora/shared/widgets/layout.dart' show categoryLabelsOf;

/// The repository of the current session. Overridden by the app composition.
final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => throw UnimplementedError('catalogRepositoryProvider not provided'),
);

/// Live TV categories.
final liveCategoriesProvider = FutureProvider<List<MediaCategory>>(
  (ref) => ref.watch(catalogRepositoryProvider).liveCategories(),
);

/// All live channels, in the order provided by the source.
final liveChannelsProvider = FutureProvider<List<LiveChannel>>(
  (ref) => ref.watch(catalogRepositoryProvider).liveChannels(),
);

/// Movie categories.
final movieCategoriesProvider = FutureProvider<List<MediaCategory>>(
  (ref) => ref.watch(catalogRepositoryProvider).movieCategories(),
);

/// All movies, most recently added to the provider's catalog first.
final moviesProvider = FutureProvider<List<Movie>>((ref) async {
  final movies = await ref.watch(catalogRepositoryProvider).movies();
  return sortEntriesByAddedAt(
    movies,
    (movie) => movie.addedAt,
    yearOf: (movie) => movie.year,
  );
});

/// Series categories.
final seriesCategoriesProvider = FutureProvider<List<MediaCategory>>(
  (ref) => ref.watch(catalogRepositoryProvider).seriesCategories(),
);

/// All series, most recently added to the provider's catalog first.
final seriesListProvider = FutureProvider<List<Series>>((ref) async {
  final series = await ref.watch(catalogRepositoryProvider).series();
  return sortEntriesByAddedAt(
    series,
    (item) => item.addedAt,
    yearOf: (item) => item.year,
  );
});

/// Where trending lists come from, or null when there is none (no TMDB token,
/// or Demo Mode). Overridden by the app composition.
final trendingSourceProvider = Provider<TrendingSource?>((ref) => null);

/// Catalog movies that are trending this week, in trending order. Empty when
/// there is no source or it fails: the row then simply does not show.
final trendingMoviesProvider = FutureProvider<List<Movie>>((ref) async {
  final source = ref.watch(trendingSourceProvider);
  if (source == null) return const [];
  // Ask TMDB right away, alongside the catalog: only the match needs both,
  // so the wait is the slower of the two instead of their sum. A TMDB
  // failure hides the row; a catalog failure still surfaces as before.
  final trending = _trendingOrNull(source.movies);
  final movies = await ref.watch(moviesProvider.future);
  final titles = await trending;
  if (titles == null) return const [];
  return matchTrending(titles, movies, yearOf: (m) => m.year);
});

/// Catalog series that are trending this week, in trending order. Empty when
/// there is no source or it fails.
final trendingSeriesProvider = FutureProvider<List<Series>>((ref) async {
  final source = ref.watch(trendingSourceProvider);
  if (source == null) return const [];
  final trending = _trendingOrNull(source.series);
  final series = await ref.watch(seriesListProvider.future);
  final titles = await trending;
  if (titles == null) return const [];
  return matchTrending(
    titles,
    series,
    yearOf: (s) => s.year,
    laterYearsMatch: true,
  );
});

/// The trending titles, or null when the source fails: the row then simply
/// does not show.
Future<List<TrendingTitle>?> _trendingOrNull(
  Future<List<TrendingTitle>> Function() fetch,
) async {
  try {
    return await fetch();
  } on Object {
    return null;
  }
}

/// Extra information of a movie.
// ignore: specify_nonobvious_property_types
final movieDetailProvider = FutureProvider.family<MovieDetail, Movie>(
  (ref, movie) => ref.watch(catalogRepositoryProvider).movieDetail(movie),
);

/// Seasons and episodes of a series.
// ignore: specify_nonobvious_property_types
final seriesDetailProvider = FutureProvider.family<SeriesDetail, Series>(
  (ref, series) => ref.watch(catalogRepositoryProvider).seriesDetail(series),
);

/// Holds the category and text filter of one section.
class CatalogQueryNotifier extends Notifier<CatalogQuery> {
  /// Starts with no category filter so search covers the whole section.
  new();

  @override
  CatalogQuery build() => const CatalogQuery();

  /// Selects [id], or clears the category filter when it is already selected.
  void selectCategory(int? id) =>
      state = state.withCategory(state.categoryId == id ? null : id);

  /// Sets the search text.
  void setText(String text) => state = state.withText(text);

  /// Shows the whole catalog as a grid.
  void browseAll() => state = state.withBrowseAll();
}

/// Filter of the Live TV section.
final liveQueryProvider = NotifierProvider<CatalogQueryNotifier, CatalogQuery>(
  CatalogQueryNotifier.new,
);

/// Filter of the Movies section.
final movieQueryProvider = NotifierProvider<CatalogQueryNotifier, CatalogQuery>(
  CatalogQueryNotifier.new,
);

/// Filter of the Series section.
final seriesQueryProvider =
    NotifierProvider<CatalogQueryNotifier, CatalogQuery>(
      CatalogQueryNotifier.new,
    );

/// Live channels after applying [liveQueryProvider].
final filteredLiveProvider = Provider<AsyncValue<List<LiveChannel>>>((ref) {
  final query = ref.watch(liveQueryProvider);
  return ref
      .watch(liveChannelsProvider)
      .whenData((items) => filterEntries(items, query));
});

/// Filtered live channels with copies of one channel sharing a group.
final filteredLiveGroupsProvider =
    Provider<AsyncValue<List<CopyGroup<LiveChannel>>>>(
      (ref) => ref
          .watch(filteredLiveProvider)
          .whenData(
            (items) => groupChannelCopies(items, titleOf: (c) => c.title),
          ),
    );

/// Movies after applying [movieQueryProvider].
final filteredMoviesProvider = Provider<AsyncValue<List<Movie>>>((ref) {
  final query = ref.watch(movieQueryProvider);
  return ref
      .watch(moviesProvider)
      .whenData((items) => filterEntries(items, query));
});

/// Every movie id mapped to the copies of its title (4K, HD...).
final movieCopiesProvider = FutureProvider<Map<int, CopyGroup<Movie>>>((
  ref,
) async {
  final movies = await ref.watch(moviesProvider.future);
  final groups = groupCopies(
    movies,
    titleOf: (m) => m.title,
    yearOf: (m) => m.year,
  );
  return {
    for (final g in groups)
      for (final m in g.copies) m.id: g,
  };
});

/// [filteredMoviesProvider] with each title once, as its copies.
final filteredMovieGroupsProvider =
    Provider<AsyncValue<List<CopyGroup<Movie>>>>((ref) {
      final index = ref.watch(movieCopiesProvider).value ?? const {};
      return ref
          .watch(filteredMoviesProvider)
          .whenData((items) => dedupeCopies(items, (m) => index[m.id]));
    });

/// Every series id mapped to the copies of its title (4K, HD...).
final seriesCopiesProvider = FutureProvider<Map<int, CopyGroup<Series>>>((
  ref,
) async {
  final series = await ref.watch(seriesListProvider.future);
  final groups = groupCopies(
    series,
    titleOf: (s) => s.title,
    yearOf: (s) => s.year,
  );
  return {
    for (final g in groups)
      for (final s in g.copies) s.id: g,
  };
});

/// [filteredSeriesProvider] with each title once, as its copies.
final filteredSeriesGroupsProvider =
    Provider<AsyncValue<List<CopyGroup<Series>>>>((ref) {
      final index = ref.watch(seriesCopiesProvider).value ?? const {};
      return ref
          .watch(filteredSeriesProvider)
          .whenData((items) => dedupeCopies(items, (s) => index[s.id]));
    });

/// Movies home rows: recently added, then one row per category.
final movieShelvesProvider = Provider<List<CatalogShelf<Movie>>>((ref) {
  final movies = ref.watch(moviesProvider).value ?? const <Movie>[];
  final categories =
      ref.watch(movieCategoriesProvider).value ?? const <MediaCategory>[];
  final index = ref.watch(movieCopiesProvider).value ?? const {};
  return buildShelves(
    movies,
    categories,
    groupOf: (m) => index[m.id],
    categoryOf: (m) => m.categoryId,
  );
});

/// Series home rows: recently added, then one row per category.
final seriesShelvesProvider = Provider<List<CatalogShelf<Series>>>((ref) {
  final series = ref.watch(seriesListProvider).value ?? const <Series>[];
  final categories =
      ref.watch(seriesCategoriesProvider).value ?? const <MediaCategory>[];
  final index = ref.watch(seriesCopiesProvider).value ?? const {};
  return buildShelves(
    series,
    categories,
    groupOf: (s) => index[s.id],
    categoryOf: (s) => s.categoryId,
  );
});

/// One home row: a title, the category it previews (null for "recent")
/// and its titles.
typedef CatalogShelf<T> = ({
  String title,
  int? categoryId,
  List<CopyGroup<T>> items,
});

/// Home rows for [items] (already in display order): "Recién añadidas"
/// with the first [perShelf] titles, then one row per non-empty category.
List<CatalogShelf<T>> buildShelves<T>(
  List<T> items,
  List<MediaCategory> categories, {
  required CopyGroup<T>? Function(T item) groupOf,
  required int? Function(T item) categoryOf,
  int perShelf = 20,
}) {
  if (items.isEmpty) return const [];
  final byCategory = <int, List<T>>{};
  for (final item in items) {
    final id = categoryOf(item);
    if (id != null) byCategory.putIfAbsent(id, () => []).add(item);
  }
  final labels = categoryLabelsOf([for (final c in categories) c.name]);
  List<CopyGroup<T>> first(List<T> list) => dedupeCopies(
    list.take(perShelf * 3).toList(),
    groupOf,
  ).take(perShelf).toList();
  return [
    (title: 'Recién añadidas', categoryId: null, items: first(items)),
    for (var i = 0; i < categories.length; i++)
      if (byCategory[categories[i].id] case final list?)
        (title: labels[i], categoryId: categories[i].id, items: first(list)),
  ];
}

/// [items] as copy groups, each group once, in the order of [items].
List<CopyGroup<T>> dedupeCopies<T>(
  List<T> items,
  CopyGroup<T>? Function(T item) groupOf,
) {
  final seen = <CopyGroup<T>>{};
  return [
    for (final item in items)
      if (groupOf(item) case final group?)
        if (seen.add(group)) group else ...[]
      else
        CopyGroup([item]),
  ];
}

/// Series after applying [seriesQueryProvider].
final filteredSeriesProvider = Provider<AsyncValue<List<Series>>>((ref) {
  final query = ref.watch(seriesQueryProvider);
  return ref
      .watch(seriesListProvider)
      .whenData((items) => filterEntries(items, query));
});

/// Movies grouped by category id, for the category rows.
final moviesByCategoryProvider = Provider<Map<int, List<Movie>>>((ref) {
  final movies = ref.watch(moviesProvider).value ?? const <Movie>[];
  final result = <int, List<Movie>>{};
  for (final m in movies) {
    final id = m.categoryId;
    if (id != null) (result[id] ??= []).add(m);
  }
  return result;
});
