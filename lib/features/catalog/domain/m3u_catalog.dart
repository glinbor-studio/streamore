import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:streamora/features/catalog/domain/m3u_playlist.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/shared/text_normalizer.dart';

/// A playlist mapped onto the catalog models: live channels, movies
/// and series with their categories, ready for `CatalogRepository`.
///
/// Ids are synthetic but stable: a hash of the entry identity (kind,
/// normalized title, group, playback file name), so favourites,
/// recents and progress survive playlist reordering and refreshes.
/// They live in a high range so they do not collide with Xtream or
/// demo ids of another account on the same device.
@immutable
class M3uCatalog {
  /// Creates a mapped catalog.
  const new({
    required this.liveCategories,
    required this.liveChannels,
    required this.movieCategories,
    required this.movies,
    required this.seriesCategories,
    required this.series,
    required this.episodesBySeriesId,
  });

  /// Live categories in playlist appearance order.
  final List<MediaCategory> liveCategories;

  /// Live channels in playlist order.
  final List<LiveChannel> liveChannels;

  /// Movie categories in playlist appearance order.
  final List<MediaCategory> movieCategories;

  /// Movies in playlist order.
  final List<Movie> movies;

  /// Series categories in playlist appearance order.
  final List<MediaCategory> seriesCategories;

  /// Series in first-episode appearance order.
  final List<Series> series;

  /// Episodes grouped by series id, then by season.
  final Map<int, Map<int, List<Episode>>> episodesBySeriesId;

  /// Seasons and episodes of [series].
  SeriesDetail seriesDetail(Series series) => SeriesDetail(
    series: series,
    episodesBySeason: episodesBySeriesId[series.id] ?? const {},
  );
}

/// Maps a parsed [playlist] onto catalog models.
M3uCatalog buildM3uCatalog(M3uPlaylist playlist) {
  final liveCategories = _CategoryIndex('live');
  final movieCategories = _CategoryIndex('movie');
  final seriesCategories = _CategoryIndex('series');
  final ids = _StableIds();
  final live = <LiveChannel>[];
  final movies = <Movie>[];
  final seriesByKey = <String, Series>{};
  final episodes = <int, Map<int, List<Episode>>>{};
  final episodeCounts = <int, int>{};

  for (final entry in playlist.entries) {
    switch (entry.kind) {
      case M3uEntryKind.live:
        final categoryIds = [
          for (final group in entry.groups) liveCategories.idOf(group),
        ];
        live.add(
          LiveChannel(
            id: ids.idOf(_identity('live', entry)),
            title: entry.name,
            logoUrl: entry.logoUrl,
            categoryId: categoryIds.firstOrNull,
            categoryIds: categoryIds,
            directUrl: entry.url,
            epgChannelId: entry.tvgId,
          ),
        );
      case M3uEntryKind.movie:
        movies.add(
          Movie(
            id: ids.idOf(_identity('movie', entry)),
            title: entry.name,
            posterUrl: entry.logoUrl,
            categoryId: entry.groups.isEmpty
                ? null
                : movieCategories.idOf(entry.groups.first),
            year: _yearOf(entry.name),
            extension: _extensionOf(entry.url),
            directUrl: entry.url,
          ),
        );
      case M3uEntryKind.episode:
        final title = entry.cleanedSeriesTitle;
        final group = entry.groups.firstOrNull;
        final key = entry.seriesId ?? TextNormalizer.normalize(title);
        final series = seriesByKey.putIfAbsent(
          key,
          () => Series(
            id: ids.idOf('series|${TextNormalizer.normalize(title)}|$group'),
            title: title,
            coverUrl: entry.logoUrl,
            categoryId: group == null ? null : seriesCategories.idOf(group),
            year: _yearOf(title),
          ),
        );
        final fromName = entry.nameEpisode;
        final season = entry.season ?? fromName?.season ?? 1;
        final count = (episodeCounts[series.id] ?? 0) + 1;
        episodeCounts[series.id] = count;
        final number = entry.episode ?? fromName?.episode ?? count;
        final bySeason = episodes.putIfAbsent(series.id, () => {});
        bySeason
            .putIfAbsent(season, () => [])
            .add(
              Episode(
                id: ids.idOf(
                  'episode|${series.id}|$season|$number|'
                  '${_fileName(entry.url)}',
                ),
                season: season,
                number: number,
                title: entry.name,
                imageUrl: entry.logoUrl,
                extension: _extensionOf(entry.url),
                directUrl: entry.url,
              ),
            );
    }
  }

  for (final bySeason in episodes.values) {
    for (final seasonEpisodes in bySeason.values) {
      seasonEpisodes.sort((a, b) => a.number.compareTo(b.number));
    }
  }

  return M3uCatalog(
    liveCategories: liveCategories.categories,
    liveChannels: live,
    movieCategories: movieCategories.categories,
    movies: movies,
    seriesCategories: seriesCategories.categories,
    series: seriesByKey.values.toList(),
    episodesBySeriesId: episodes,
  );
}

String _identity(String kind, M3uEntry entry) =>
    '$kind|${TextNormalizer.normalize(entry.name)}|'
    '${entry.groups.firstOrNull ?? ''}|${_fileName(entry.url)}';

String _fileName(String url) {
  final segments = Uri.tryParse(url)?.pathSegments ?? const <String>[];
  return segments.isEmpty ? '' : segments.last.toLowerCase();
}

String _extensionOf(String url) {
  final name = _fileName(url);
  final dot = name.lastIndexOf('.');
  if (dot < 0 || dot == name.length - 1) return 'mp4';
  return name.substring(dot + 1);
}

final _yearPattern = RegExp(r'\((19\d{2}|20\d{2})\)');

String? _yearOf(String title) => _yearPattern.firstMatch(title)?.group(1);

/// Categories of one section, in appearance order, with stable ids.
class _CategoryIndex {
  new(this._section);

  final String _section;
  final _byName = <String, MediaCategory>{};

  int idOf(String name) => _byName
      .putIfAbsent(
        name,
        () => MediaCategory(
          id: _stableId('category|$_section|${TextNormalizer.normalize(name)}'),
          name: name,
        ),
      )
      .id;

  List<MediaCategory> get categories => _byName.values.toList();
}

/// Mints stable ids, resolving the rare hash collision (and exact
/// duplicate identities) deterministically by probing forward.
class _StableIds {
  final _used = <int>{};

  int idOf(String identity) {
    var id = _stableId(identity);
    while (!_used.add(id)) {
      id++;
    }
    return id;
  }
}

/// FNV-1a over the identity, folded into a high positive range.
int _stableId(String identity) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(identity)) {
    hash ^= byte;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return 0x40000000 | (hash & 0x3fffffff);
}
