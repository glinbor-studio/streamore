import 'dart:async';

import 'package:streamora/features/catalog/domain/catalog_repository.dart';
import 'package:streamora/features/catalog/domain/catalog_snapshot.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/shared/perf/perf_metrics.dart';

/// Memoizes every request of an inner repository in memory.
///
/// Failed requests are not cached, so a retry hits the source again.
///
/// With a snapshot store, the lists saved in an earlier launch are
/// served at once and downloaded again behind them; [refreshes] tells
/// when a list changed.
class CachedCatalogRepository implements CatalogRepository {
  /// Wraps [_inner], optionally keeping its lists in [snapshots].
  new(this._inner, {CatalogSnapshotStore? snapshots}) : _snapshots = snapshots;

  final CatalogRepository _inner;
  final CatalogSnapshotStore? _snapshots;
  final _refreshes = StreamController<CatalogSection>.broadcast();
  final Map<String, Object> _cache = {};

  Future<T> _once<T>(String key, Future<T> Function() load) {
    final cached = _cache[key];
    if (cached != null) return cached as Future<T>;
    final future = load();
    _cache[key] = future;
    // Forget failures so a retry reloads; callers still get the error.
    unawaited(
      future.then<void>(
        (_) {},
        onError: (Object _) {
          _cache.remove(key);
        },
      ),
    );
    return future;
  }

  /// Lists whose fresh download differs from the one being shown.
  Stream<CatalogSection> get refreshes => _refreshes.stream;

  /// Stops announcing refreshes.
  void dispose() => unawaited(_refreshes.close());

  Future<List<T>> _section<T extends Object>(
    CatalogSection section,
    Future<List<T>> Function() load,
  ) {
    final snapshots = _snapshots;
    return _once(
      section.name,
      snapshots == null ? load : () => _savedOrLoaded(section, load, snapshots),
    );
  }

  Future<List<T>> _savedOrLoaded<T extends Object>(
    CatalogSection section,
    Future<List<T>> Function() load,
    CatalogSnapshotStore snapshots,
  ) async {
    List<T>? saved;
    try {
      saved = (await snapshots.read(section))?.cast<T>().toList();
    } on Object {
      // Damaged files must never break the catalog: download instead.
    }
    if (saved != null && saved.isNotEmpty) {
      perfMark('streamora.catalog.saved.${section.name}');
      unawaited(_refresh(section, load, snapshots));
      return saved;
    }
    final items = await load();
    perfMark('streamora.catalog.downloaded.${section.name}');
    unawaited(_save(section, items, snapshots));
    return items;
  }

  /// Downloads a list already served from disk. A failure or an empty
  /// answer keeps the saved one on screen.
  Future<void> _refresh<T extends Object>(
    CatalogSection section,
    Future<List<T>> Function() load,
    CatalogSnapshotStore snapshots,
  ) async {
    try {
      final items = await load();
      perfMark('streamora.catalog.downloaded.${section.name}');
      if (items.isEmpty) return;
      final changed = await _save(section, items, snapshots);
      if (!changed || _refreshes.isClosed) return;
      _cache[section.name] = Future<List<T>>.value(items);
      _refreshes.add(section);
    } on Object {
      // Offline or provider down: the next launch tries again.
    }
  }

  /// Saves [items] and returns whether they changed. When they cannot be
  /// saved they count as changed, so the fresh list is still shown.
  Future<bool> _save(
    CatalogSection section,
    List<Object> items,
    CatalogSnapshotStore snapshots,
  ) async {
    try {
      return await snapshots.write(section, items);
    } on Object {
      return true;
    }
  }

  /// Drops everything so the next request reloads from the source.
  void clear() => _cache.clear();

  @override
  Future<List<MediaCategory>> liveCategories() =>
      _section(CatalogSection.liveCategories, _inner.liveCategories);

  @override
  Future<List<LiveChannel>> liveChannels() =>
      _section(CatalogSection.liveChannels, _inner.liveChannels);

  // Not memoized: the guide refreshes on its own schedule (the EPG
  // provider), so caching it here would serve a stale guide forever.
  @override
  Future<EpgGuide> liveGuide() => _inner.liveGuide();

  // Not memoized either: the player asks again when the short EPG it
  // holds runs out, and a memoized copy would never move on.
  @override
  Future<List<EpgProgramme>> channelGuide(LiveChannel channel) =>
      _inner.channelGuide(channel);

  @override
  Future<List<MediaCategory>> movieCategories() =>
      _section(CatalogSection.movieCategories, _inner.movieCategories);

  @override
  Future<List<Movie>> movies() => _section(CatalogSection.movies, _inner.movies);

  @override
  Future<MovieDetail> movieDetail(Movie movie) =>
      _once('movie:${movie.id}', () => _inner.movieDetail(movie));

  @override
  Future<List<MediaCategory>> seriesCategories() =>
      _section(CatalogSection.seriesCategories, _inner.seriesCategories);

  @override
  Future<List<Series>> series() => _section(CatalogSection.series, _inner.series);

  @override
  Future<SeriesDetail> seriesDetail(Series series) =>
      _once('series:${series.id}', () => _inner.seriesDetail(series));

  @override
  String liveUrl(LiveChannel channel) => _inner.liveUrl(channel);

  @override
  String movieUrl(Movie movie) => _inner.movieUrl(movie);

  @override
  String episodeUrl(Episode episode) => _inner.episodeUrl(episode);
}
