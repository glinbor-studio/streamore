import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:streamora/features/catalog/domain/trending.dart';

/// Raised when TMDB answers with an error or something unreadable.
class TmdbException implements Exception {
  /// Creates the exception with a short [message].
  const new(this.message);

  /// What went wrong.
  final String message;

  @override
  String toString() => 'TmdbException: $message';
}

/// Weekly trending lists from TMDB (https://www.themoviedb.org), in Spanish.
///
/// Only fixed public lists are requested: nothing about the user's provider
/// or catalog is sent. Each list is [pages] requests of 20 titles.
class TmdbTrendingSource implements TrendingSource {
  /// Creates the source with a TMDB API read access token.
  new({required this._token, this.pages = 3, http.Client? client})
    : _client = client ?? http.Client();

  final String _token;
  final http.Client _client;

  /// Pages of 20 titles requested per list.
  final int pages;

  @override
  Future<List<TrendingTitle>> movies() => _list('movie');

  @override
  Future<List<TrendingTitle>> series() => _list('tv');

  Future<List<TrendingTitle>> _list(String kind) async {
    // Pages are independent: ask for them all at once and parse in page
    // order afterwards, so ranks stay as TMDB ordered them.
    final pageItems = await Future.wait([
      for (var page = 1; page <= pages; page++) _page(kind, page),
    ]);
    final result = <TrendingTitle>[];
    for (final items in pageItems) {
      for (final item in items) {
        final parsed = _parse(item, result.length);
        if (parsed != null) result.add(parsed);
      }
    }
    return result;
  }

  Future<List<Map<String, dynamic>>> _page(String kind, int page) async {
    final url = Uri.https('api.themoviedb.org', '/3/trending/$kind/week', {
      'language': 'es-ES',
      'page': '$page',
    });
    final response = await _client.get(
      url,
      headers: {
        'Authorization': 'Bearer $_token',
        'Accept': 'application/json',
      },
    );
    if (response.statusCode != 200) {
      throw TmdbException('HTTP ${response.statusCode}');
    }
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    final items = body is Map<String, dynamic> ? body['results'] : null;
    if (items is! List) throw const TmdbException('No results');
    return items.whereType<Map<String, dynamic>>().toList();
  }

  static TrendingTitle? _parse(Map<String, dynamic> item, int rank) {
    final id = item['id'];
    final title = (item['title'] ?? item['name']) as String?;
    if (id is! int || title == null || title.trim().isEmpty) return null;
    final date = (item['release_date'] ?? item['first_air_date']) as String?;
    return TrendingTitle(
      tmdbId: id,
      rank: rank,
      title: title,
      originalTitle:
          (item['original_title'] ?? item['original_name']) as String?,
      year: date == null || date.length < 4
          ? null
          : int.tryParse(date.substring(0, 4)),
    );
  }
}
