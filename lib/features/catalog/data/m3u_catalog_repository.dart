import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:http/http.dart' as http;
import 'package:streamora/features/catalog/data/m3u_playlist_loader.dart';
import 'package:streamora/features/catalog/data/xmltv_parser.dart';
import 'package:streamora/features/catalog/domain/catalog_repository.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/m3u_catalog.dart';
import 'package:streamora/features/catalog/domain/m3u_playlist.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/shared/user_agent_client.dart';

/// Loads and parses the playlist at a URL. Injectable for tests.
typedef M3uPlaylistSource = Future<M3uPlaylist> Function(String url);

/// Loads the guide from the given URLs. Injectable for tests.
typedef M3uGuideSource = Future<EpgGuide> Function(List<String> urls);

/// [CatalogRepository] backed by one M3U playlist.
///
/// The playlist is downloaded and parsed once and shared by every
/// section; a failed load is evicted so retrying refetches, and a
/// failed refresh keeps the last good catalog of the session. The
/// guide comes from the manual EPG URL when given, else from the
/// header (`url-tvg`/`x-tvg-url`); a broken guide yields an empty
/// guide and never blocks the catalog.
class M3uCatalogRepository implements CatalogRepository {
  /// Creates the repository for a playlist [playlistUrl] and an
  /// optional manual [epgUrl].
  new({
    required this.playlistUrl,
    this.epgUrl,
    M3uPlaylistSource? loadPlaylist,
    M3uGuideSource? loadGuide,
  }) : _loadPlaylist = loadPlaylist ?? M3uPlaylistLoader().load,
       _loadGuide = loadGuide ?? loadXmltvGuide;

  /// Playlist URL. Can embed credentials: never log it.
  final String playlistUrl;

  /// Manual guide URL; wins over the header one.
  final String? epgUrl;

  final M3uPlaylistSource _loadPlaylist;
  final M3uGuideSource _loadGuide;

  Future<({M3uPlaylist playlist, M3uCatalog catalog})>? _loading;
  ({M3uPlaylist playlist, M3uCatalog catalog})? _lastGood;

  Future<({M3uPlaylist playlist, M3uCatalog catalog})> _catalog() {
    return _loading ??= () async {
      try {
        final playlist = await _loadPlaylist(playlistUrl);
        final loaded = (playlist: playlist, catalog: buildM3uCatalog(playlist));
        _lastGood = loaded;
        return loaded;
      } on Object {
        _loading = null;
        final lastGood = _lastGood;
        if (lastGood != null) return lastGood;
        rethrow;
      }
    }();
  }

  @override
  Future<List<MediaCategory>> liveCategories() async =>
      (await _catalog()).catalog.liveCategories;

  @override
  Future<List<LiveChannel>> liveChannels() async =>
      (await _catalog()).catalog.liveChannels;

  @override
  Future<EpgGuide> liveGuide() async {
    try {
      final manual = epgUrl?.trim();
      final urls = (manual != null && manual.isNotEmpty)
          ? [manual]
          : (await _catalog()).playlist.epgUrls;
      if (urls.isEmpty) return EpgGuide.empty;
      return await _loadGuide(urls);
    } on Object {
      return EpgGuide.empty;
    }
  }

  @override
  Future<List<EpgProgramme>> channelGuide(LiveChannel channel) async =>
      (await liveGuide()).programmesFor([channel.epgChannelId]);

  @override
  Future<List<MediaCategory>> movieCategories() async =>
      (await _catalog()).catalog.movieCategories;

  @override
  Future<List<Movie>> movies() async => (await _catalog()).catalog.movies;

  @override
  Future<MovieDetail> movieDetail(Movie movie) async => MovieDetail(
    plot: movie.plot,
    genre: movie.genre,
    backdropUrl: movie.posterUrl,
  );

  @override
  Future<List<MediaCategory>> seriesCategories() async =>
      (await _catalog()).catalog.seriesCategories;

  @override
  Future<List<Series>> series() async => (await _catalog()).catalog.series;

  @override
  Future<SeriesDetail> seriesDetail(Series series) async =>
      (await _catalog()).catalog.seriesDetail(series);

  @override
  String liveUrl(LiveChannel channel) => channel.directUrl ?? '';

  @override
  String movieUrl(Movie movie) => movie.directUrl ?? '';

  @override
  String episodeUrl(Episode episode) => episode.directUrl ?? '';
}

/// Downloads XMLTV guides (plain or gzipped) and merges them.
/// Failures of individual URLs are skipped; the result is an empty
/// guide when nothing usable arrives.
Future<EpgGuide> loadXmltvGuide(List<String> urls) async {
  final client = UserAgentClient();
  try {
    final byChannelId = <String, List<EpgProgramme>>{};
    for (final url in urls) {
      final programmes = await _oneGuide(client, url);
      if (programmes == null) continue;
      for (final entry in programmes.entries) {
        (byChannelId[entry.key] ??= []).addAll(entry.value);
      }
    }
    return EpgGuide(byChannelId);
  } finally {
    client.close();
  }
}

Future<Map<String, List<EpgProgramme>>?> _oneGuide(
  http.Client client,
  String url,
) async {
  final uri = Uri.tryParse(url.trim());
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty) {
    return null;
  }
  try {
    final response = await client
        .send(http.Request('GET', uri))
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) return null;
    final bytes = <int>[];
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 30),
    )) {
      bytes.addAll(chunk);
      if (bytes.length > 128 * 1024 * 1024) return null;
    }
    var data = bytes;
    if (data.length > 2 && data[0] == 0x1f && data[1] == 0x8b) {
      data = gzip.decode(data);
    }
    final text = _decodeText(data);
    return text.length > 512 * 1024
        ? await Isolate.run(() => parseXmltvProgrammes(text))
        : parseXmltvProgrammes(text);
  } on Object {
    return null;
  }
}

String _decodeText(List<int> data) {
  try {
    return utf8.decode(data);
  } on FormatException {
    return latin1.decode(data);
  }
}
