import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:streamora/features/catalog/data/prefs_hidden_live_categories_repository.dart';
import 'package:streamora/features/catalog/domain/cached_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/catalog_query.dart';
import 'package:streamora/features/catalog/domain/catalog_repository.dart';
import 'package:streamora/features/catalog/domain/catalog_snapshot.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/trending.dart';
import 'package:streamora/shared/widgets/layout.dart' show categoryLabelsOf;

/// The repository of the current session. Overridden by the app composition.
final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => throw UnimplementedError('catalogRepositoryProvider not provided'),
);

/// Whether the current catalog comes from an M3U playlist, so empty
/// sections can blame the playlist instead of the provider.
/// Overridden by the app composition.
final isM3uCatalogProvider = Provider<bool>((ref) => false);

/// The current repository, reloading the calling provider when a list
/// served from disk is replaced by a newer download. The previous list
/// stays on screen meanwhile.
CatalogRepository _repositoryFor(Ref ref, CatalogSection section) {
  final repository = ref.watch(catalogRepositoryProvider);
  if (repository is CachedCatalogRepository) {
    final subscription = repository.refreshes
        .where((refreshed) => refreshed == section)
        .listen((_) => ref.invalidateSelf());
    ref.onDispose(() => unawaited(subscription.cancel()));
  }
  return repository;
}

/// Live TV categories.
final liveCategoriesProvider = FutureProvider<List<MediaCategory>>(
  (ref) => _repositoryFor(ref, CatalogSection.liveCategories).liveCategories(),
);

/// All live channels, in the order provided by the source.
final liveChannelsProvider = FutureProvider<List<LiveChannel>>(
  (ref) => _repositoryFor(ref, CatalogSection.liveChannels).liveChannels(),
);

/// Guide plus the instant the cards should paint against, so the
/// progress bar moves without refetching the guide.
typedef EpgState = ({EpgGuide guide, DateTime now});

/// Loads the programme guide when Live is entered, alongside the
/// channels and without blocking the grid: cards paint with an empty
/// programme area until it arrives, and stay that way if it fails.
class EpgGuideNotifier extends AsyncNotifier<EpgState> {
  Timer? _tick;
  Timer? _refresh;

  /// Bumped on every build (a new session), so a reload still in
  /// flight for the old session cannot overwrite the new guide.
  int _generation = 0;

  @override
  Future<EpgState> build() async {
    final repository = ref.watch(catalogRepositoryProvider);
    final generation = ++_generation;
    _tick?.cancel();
    _refresh?.cancel();
    ref.onDispose(() {
      _tick?.cancel();
      _refresh?.cancel();
    });
    // Repaint progress every minute; refetch the guide every 45.
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (generation != _generation || !ref.mounted) return;
      final current = state.value;
      if (current != null) {
        state = AsyncData((guide: current.guide, now: clock.now()));
      }
    });
    try {
      final guide = await repository.liveGuide();
      _scheduleRefresh(repository, generation, const Duration(minutes: 45));
      return (guide: guide, now: clock.now());
    } on Object {
      // No guide is not an error state for the grid; retry sooner.
      _scheduleRefresh(repository, generation, const Duration(minutes: 5));
      return (guide: EpgGuide.empty, now: clock.now());
    }
  }

  void _scheduleRefresh(
    CatalogRepository repository,
    int generation,
    Duration delay,
  ) {
    _refresh?.cancel();
    _refresh = Timer(delay, () => unawaited(_reload(repository, generation)));
  }

  Future<void> _reload(CatalogRepository repository, int generation) async {
    try {
      final guide = await repository.liveGuide();
      if (generation != _generation || !ref.mounted) return;
      state = AsyncData((guide: guide, now: clock.now()));
      _scheduleRefresh(repository, generation, const Duration(minutes: 45));
    } on Object {
      if (generation != _generation || !ref.mounted) return;
      // Keep whatever guide is on screen and try again later.
      _scheduleRefresh(repository, generation, const Duration(minutes: 5));
    }
  }
}

/// The programme guide of the current session.
final epgGuideProvider = AsyncNotifierProvider<EpgGuideNotifier, EpgState>(
  EpgGuideNotifier.new,
);

/// Movie categories.
final movieCategoriesProvider = FutureProvider<List<MediaCategory>>(
  (ref) =>
      _repositoryFor(ref, CatalogSection.movieCategories).movieCategories(),
);

/// All movies, most recently added to the provider's catalog first.
final moviesProvider = FutureProvider<List<Movie>>((ref) async {
  final movies = await _repositoryFor(ref, CatalogSection.movies).movies();
  return sortEntriesByAddedAt(
    movies,
    (movie) => movie.addedAt,
    yearOf: (movie) => movie.year,
  );
});

/// Series categories.
final seriesCategoriesProvider = FutureProvider<List<MediaCategory>>(
  (ref) =>
      _repositoryFor(ref, CatalogSection.seriesCategories).seriesCategories(),
);

/// All series, most recently added to the provider's catalog first.
final seriesListProvider = FutureProvider<List<Series>>((ref) async {
  final series = await _repositoryFor(ref, CatalogSection.series).series();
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

  /// Clears the category filter, back to «Todas».
  void clearCategory() => state = state.withCategory(null);

  /// Sets the search text.
  void setText(String text) => state = state.withText(text);

  /// Shows the whole catalog as a grid.
  void browseAll() => state = state.withBrowseAll();

  /// Picks a category from the Movies/Series picker: "Todas" (null)
  /// on the home rows opens the whole catalog grid, since no fixed
  /// row leads there any more; elsewhere null clears back home.
  void pickCategory(int? id) {
    if (id == null && state.isEmpty) {
      browseAll();
    } else {
      selectCategory(id);
    }
  }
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

/// Where the hidden live categories of each account are stored.
/// Override in tests.
final hiddenLiveCategoriesRepositoryProvider =
    Provider<HiddenLiveCategoriesRepository>(
      (ref) => PrefsHiddenLiveCategoriesRepository(),
    );

/// Account whose hidden live categories apply. The app composition
/// derives it from the session (server+username, no password); the
/// default is the Demo Mode selection.
final hiddenLiveCategoriesAccountKeyProvider = Provider<String>(
  (ref) => demoHiddenLiveCategoriesAccountKey,
);

/// Loads and updates the hidden live categories of the current
/// account, pruning ids the provider no longer has once the category
/// list arrives. New categories start visible by construction.
class HiddenLiveCategoriesNotifier extends AsyncNotifier<HiddenLiveCategories> {
  /// Creates the notifier.
  new();

  String _accountKey = demoHiddenLiveCategoriesAccountKey;

  HiddenLiveCategoriesRepository get _repo =>
      ref.read(hiddenLiveCategoriesRepositoryProvider);

  @override
  Future<HiddenLiveCategories> build() async {
    _accountKey = ref.watch(hiddenLiveCategoriesAccountKeyProvider);
    final repo = ref.watch(hiddenLiveCategoriesRepositoryProvider);
    // Prune stale ids when the category list arrives, without
    // rebuilding (and reloading) this notifier.
    ref.listen(liveCategoriesProvider, (_, next) {
      final categories = next.value;
      if (categories != null) unawaited(_prune(categories));
    });
    HiddenLiveCategories loaded;
    try {
      loaded = await repo.load(_accountKey);
    } on Object {
      // A broken store must not break the grid; nothing hidden.
      loaded = const HiddenLiveCategories();
    }
    final categories = ref.read(liveCategoriesProvider).value;
    if (categories == null) return loaded;
    final pruned = loaded.prunedTo(categories.map((c) => c.id));
    if (pruned != loaded) {
      try {
        await repo.save(_accountKey, pruned);
      } on Object {
        // Best effort: the pruned selection already applies.
      }
    }
    return pruned;
  }

  Future<void> _prune(List<MediaCategory> categories) async {
    final current = state.value;
    if (current == null) return;
    final pruned = current.prunedTo(categories.map((c) => c.id));
    if (pruned == current) return;
    state = AsyncData(pruned);
    try {
      await _repo.save(_accountKey, pruned);
    } on Object {
      // Best effort: the pruned selection already applies.
    }
  }

  /// Shows or hides category [id].
  Future<void> setVisible(int id, {required bool visible}) =>
      _update((hidden) => hidden.withVisibility(id, visible: visible));

  /// Shows every category again.
  Future<void> showAll() => _update((_) => const HiddenLiveCategories());

  Future<void> _update(
    HiddenLiveCategories Function(HiddenLiveCategories) change,
  ) async {
    final next = change(state.value ?? await future);
    state = AsyncData(next);
    try {
      await _repo.save(_accountKey, next);
    } on Object {
      // The change already applies on screen; persisting is retried
      // on the next toggle.
    }
  }
}

/// Hidden live categories of the current account.
final hiddenLiveCategoriesProvider =
    AsyncNotifierProvider<HiddenLiveCategoriesNotifier, HiddenLiveCategories>(
      HiddenLiveCategoriesNotifier.new,
    );

/// Live channels after applying [liveQueryProvider] and the hidden
/// categories. Search still finds hidden channels (see
/// [filterLiveChannels]); favourites and recents read the unfiltered
/// list, so they keep showing them too.
final filteredLiveProvider = Provider<AsyncValue<List<LiveChannel>>>((ref) {
  final query = ref.watch(liveQueryProvider);
  final hidden =
      ref.watch(hiddenLiveCategoriesProvider).value ??
      const HiddenLiveCategories();
  return ref
      .watch(liveChannelsProvider)
      .whenData((items) => filterLiveChannels(items, query, hidden));
});

/// Every live channel with copies of one channel sharing a group,
/// grouped once per channel list. Grouping runs a title cleanup per
/// channel, so doing it inside a build repeated it on every rebuild
/// of the cold start (preferences, guide, categories landing).
final liveGroupsProvider = Provider<AsyncValue<List<CopyGroup<LiveChannel>>>>(
  (ref) => ref
      .watch(liveChannelsProvider)
      .whenData((items) => groupChannelCopies(items, titleOf: (c) => c.title)),
);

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

/// Movies home rows: one per non-empty provider category.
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

/// Series home rows: one per non-empty provider category.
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

/// One home row: a title, the category it previews (null for the
/// fallback row) and its titles.
typedef CatalogShelf<T> = ({
  String title,
  int? categoryId,
  List<CopyGroup<T>> items,
});

/// Home rows for [items] (already in display order): one row per
/// non-empty category, in the provider's order, each with its first
/// [perShelf] titles. When no category holds titles, a single
/// "Recién añadidas" fallback row keeps the section from going empty.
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
  final shelves = <CatalogShelf<T>>[
    for (var i = 0; i < categories.length; i++)
      if (byCategory[categories[i].id] case final list?)
        (title: labels[i], categoryId: categories[i].id, items: first(list)),
  ];
  if (shelves.isNotEmpty) return shelves;
  return [(title: 'Recién añadidas', categoryId: null, items: first(items))];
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
