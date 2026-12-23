import 'dart:convert';

import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/media_labels.dart';
import 'package:xtream_code_client/xtream_code_client.dart' as x;

/// Maps xtream_code_client models to the domain. Pure functions, so they can
/// be tested without a server.
abstract final class XtreamMappers {
  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  /// Categories without id or name are dropped.
  static List<MediaCategory> categories(List<x.Category> input) => [
    for (final c in input)
      if (c.categoryId != null && _clean(c.categoryName) != null)
        MediaCategory(id: c.categoryId!, name: _clean(c.categoryName)!),
  ];

  /// Channels without id are dropped; the name falls back to "Channel id".
  static List<LiveChannel> live(List<x.LiveStreamItem> input) => [
    for (final i in input)
      if (i.streamId != null)
        LiveChannel(
          id: i.streamId!,
          title: _clean(i.name) ?? 'Canal ${i.streamId}',
          logoUrl: _clean(i.streamIcon),
          categoryId: i.categoryId ?? _first(i.categoryIds),
          // Every category, not just the first: hiding one category
          // must keep a channel that also sits in a visible one.
          categoryIds: i.categoryIds ?? const [],
          epgChannelId: _clean(i.epgChannelId),
        ),
  ];

  /// Movies without id are dropped.
  static List<Movie> movies(List<x.VodItem> input) => [
    for (final i in input)
      if (i.streamId != null)
        Movie(
          id: i.streamId!,
          title: _clean(i.name) ?? _clean(i.title) ?? 'Película ${i.streamId}',
          posterUrl: _clean(i.streamIcon),
          categoryId: i.categoryId ?? _first(i.categoryIds),
          year: _clean(i.year),
          addedAt: i.added,
          rating: i.rating,
          extension: _clean(i.containerExtension) ?? 'mp4',
        ),
  ];

  /// Series without id are dropped.
  static List<Series> series(List<x.SeriesItem> input) => [
    for (final i in input)
      if (i.seriesId != null)
        Series(
          id: i.seriesId!,
          title: _clean(i.name) ?? _clean(i.title) ?? 'Serie ${i.seriesId}',
          coverUrl: _clean(i.cover),
          backdropUrl: _first(i.backdropPath),
          categoryId: i.categoryId ?? _first(i.categoryIds),
          plot: _clean(i.plot),
          genre: _clean(i.genre),
          rating: i.rating,
          year: _clean(i.year),
          // Xtream's series list has no `added`; `last_modified` is the only
          // timestamp it exposes and the closest signal for catalog arrival.
          addedAt: i.lastModified,
        ),
  ];

  /// Movie detail from `get_vod_info`.
  static MovieDetail movieDetail(x.VodInfo info) {
    final d = info.info;
    return MovieDetail(
      plot: _clean(d.plot) ?? _clean(d.description),
      genre: _clean(d.genre),
      cast: spacedList(_clean(d.cast) ?? _clean(d.actors)),
      director: spacedList(_clean(d.director)),
      duration: _clean(d.duration),
      backdropUrl: _first(d.backdropPath),
    );
  }

  /// Seasons and episodes from `get_series_info`.
  static SeriesDetail seriesDetail(Series series, x.SeriesInfo info) {
    final bySeason = <int, List<Episode>>{};
    for (final entry in (info.episodes ?? const {}).entries) {
      final fallbackSeason = int.tryParse(entry.key) ?? 1;
      for (final e in entry.value) {
        if (e.id == null) continue;
        final season = e.season ?? fallbackSeason;
        (bySeason[season] ??= []).add(
          Episode(
            id: e.id!,
            season: season,
            number: e.episodeNum ?? 0,
            title: _clean(e.title) == null
                ? 'Episodio ${e.episodeNum ?? ''}'.trim()
                : cleanEpisodeTitle(_clean(e.title)!),
            imageUrl: _clean(e.info.movieImage) ?? _clean(e.info.coverBig),
            plot: _clean(e.info.plot),
            duration: _clean(e.info.duration),
            extension: _clean(e.containerExtension) ?? 'mp4',
          ),
        );
      }
    }
    for (final list in bySeason.values) {
      list.sort((a, b) => a.number.compareTo(b.number));
    }
    return SeriesDetail(series: series, episodesBySeason: bySeason);
  }

  /// The guide from the XMLTV feed, indexed by channel id.
  ///
  /// Programmes far from [now] are dropped (the feed can carry days of
  /// guide for thousands of channels): the recent past and the next
  /// 48 hours stay, which covers the cards and the player guide.
  static EpgGuide epgGuide(x.EpgLite input, {DateTime? now}) {
    final at = now ?? DateTime.now();
    final from = at.subtract(const Duration(hours: 6));
    final until = at.add(const Duration(hours: 48));
    final byChannelId = <String, List<EpgProgramme>>{};
    for (final row in input.programmes) {
      final channelId = _clean(row.channelId);
      final title = _clean(row.title);
      final start = row.start;
      final end = row.stop;
      if (channelId == null || title == null || start == null) continue;
      if (end == null || !end.isAfter(start)) continue;
      if (!end.isAfter(from) || start.isAfter(until)) continue;
      (byChannelId[channelId] ??= []).add(
        EpgProgramme(
          channelId: channelId,
          title: _maybeBase64(title),
          start: start,
          end: end,
          description: switch (_clean(row.description)) {
            final description? => _maybeBase64(description),
            null => null,
          },
        ),
      );
    }
    return EpgGuide(byChannelId);
  }

  /// One channel's short EPG (`get_short_epg`), in start order.
  ///
  /// Titles and descriptions usually arrive base64-encoded there, and
  /// the instants may come as `start`/`end` or as timestamps; both
  /// spellings are read. Broken rows are dropped.
  static List<EpgProgramme> shortEpg(
    x.ChannelEpg input, {
    required String channelId,
  }) {
    final programmes = <EpgProgramme>[];
    for (final row in input.epgListings ?? const <x.EpgListing>[]) {
      final title = _clean(row.title);
      final start = row.start ?? row.startTimestamp;
      final end = row.end ?? row.stop ?? row.stopTimestamp;
      if (title == null || start == null || end == null) continue;
      if (!end.isAfter(start)) continue;
      final description = _clean(row.description);
      programmes.add(
        EpgProgramme(
          channelId: _clean(row.channelId) ?? channelId,
          title: _maybeBase64(title),
          start: start,
          end: end,
          description: description == null ? null : _maybeBase64(description),
        ),
      );
    }
    programmes.sort((a, b) => a.start.compareTo(b.start));
    return programmes;
  }

  /// Some providers send programme titles base64-encoded. Decodes only
  /// when the text is exactly base64 for readable UTF-8, so a plain
  /// title that merely looks like base64 stays untouched.
  static String _maybeBase64(String title) {
    if (title.length < 8 || title.length % 4 != 0) return title;
    if (!RegExp(r'^[A-Za-z0-9+/]+={0,2}$').hasMatch(title)) return title;
    try {
      final decoded = utf8.decode(base64Decode(title)).trim();
      if (decoded.isEmpty || base64Encode(utf8.encode(decoded)) != title) {
        return title;
      }
      final readable = decoded.runes.every(
        (rune) => rune >= 0x20 && rune != 0x7f,
      );
      return readable ? decoded : title;
    } on FormatException {
      return title;
    }
  }

  static T? _first<T>(List<T>? list) =>
      (list == null || list.isEmpty) ? null : list.first;
}
