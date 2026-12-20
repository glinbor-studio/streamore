import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:streamora/features/catalog/data/tmdb_trending_source.dart';

void main() {
  final requests = <http.Request>[];

  http.Client client(Map<String, Object?> Function(Uri url) body) =>
      MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode(body(request.url)),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

  setUp(requests.clear);

  test('reads the weekly movie trends in Spanish with the token', () async {
    final source = TmdbTrendingSource(
      token: 'test-token',
      pages: 2,
      client: client(
        (url) => {
          'page': int.parse(url.queryParameters['page']!),
          'results': [
            {
              'id': url.queryParameters['page'] == '1' ? 10 : 20,
              'title': 'Título ${url.queryParameters['page']}',
              'original_title': 'Original',
              'release_date': '2024-11-20',
            },
          ],
        },
      ),
    );

    final movies = await source.movies();

    expect(requests, hasLength(2));
    final first = requests.first;
    expect(first.url.host, 'api.themoviedb.org');
    expect(first.url.path, '/3/trending/movie/week');
    expect(first.url.queryParameters['language'], 'es-ES');
    expect(first.headers['Authorization'], 'Bearer test-token');
    expect(movies.map((t) => t.tmdbId), [10, 20]);
    expect(movies.map((t) => t.rank), [0, 1]);
    expect(movies.first.title, 'Título 1');
    expect(movies.first.originalTitle, 'Original');
    expect(movies.first.year, 2024);
  });

  test('reads series names and first air dates', () async {
    final source = TmdbTrendingSource(
      token: 't',
      pages: 1,
      client: client(
        (_) => {
          'results': [
            {
              'id': 7,
              'name': 'El oso',
              'original_name': 'The Bear',
              'first_air_date': '2022-06-23',
            },
            {'id': 8, 'name': 'Sin fecha', 'first_air_date': ''},
          ],
        },
      ),
    );

    final series = await source.series();

    expect(requests.single.url.path, '/3/trending/tv/week');
    expect(series.first.title, 'El oso');
    expect(series.first.originalTitle, 'The Bear');
    expect(series.first.year, 2022);
    expect(series.last.year, isNull);
  });

  test('fails on an error status so callers can fall back', () async {
    final source = TmdbTrendingSource(
      token: 'bad',
      pages: 1,
      client: MockClient((_) async => http.Response('{}', 401)),
    );

    expect(source.movies(), throwsA(isA<TmdbException>()));
  });

  test('requests every page in parallel and keeps the rank order', () async {
    final gates = <int, Completer<void>>{};
    final started = <int>[];
    final source = TmdbTrendingSource(
      token: 't',
      client: MockClient((request) async {
        final page = int.parse(request.url.queryParameters['page']!);
        started.add(page);
        await (gates[page] = Completer<void>()).future;
        return http.Response(
          jsonEncode({
            'results': [
              {'id': page * 10, 'title': 'Título $page'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final future = source.movies();
    // Let the requests start: all three pages are asked for at once,
    // before any of them answers.
    await Future<void>.delayed(Duration.zero);
    expect(started, [1, 2, 3]);

    // Answer out of order: ranks still follow the page order.
    gates[3]!.complete();
    gates[1]!.complete();
    gates[2]!.complete();
    final movies = await future;
    expect(movies.map((t) => t.tmdbId), [10, 20, 30]);
    expect(movies.map((t) => t.rank), [0, 1, 2]);
  });
}
