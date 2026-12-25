import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:streamora/features/catalog/data/m3u_catalog_repository.dart';
import 'package:streamora/features/catalog/data/m3u_playlist_loader.dart';
import 'package:streamora/features/catalog/data/xmltv_parser.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/m3u_playlist.dart';
import 'package:streamora/features/catalog/domain/media.dart';

const _text =
    '#EXTM3U url-tvg="https://example.com/epg.xml"\n'
    '#EXTINF:-1 tvg-id="nova.es" group-title="Deportes",Nova Deportes 1\n'
    'https://example.com/live/nova.m3u8\n'
    '#EXTINF:-1 group-title="Acción",La gran aventura (2024)\n'
    'https://example.com/movie/user/pass/1.mp4\n';

M3uPlaylistLoader _loader(http.Response response) =>
    M3uPlaylistLoader(client: MockClient((_) async => response));

void main() {
  group('M3uPlaylistLoader', () {
    test('downloads and parses a playlist', () async {
      final playlist = await _loader(http.Response(_text, 200))
          .load('https://example.com/list.m3u');
      expect(playlist.entries, hasLength(2));
      expect(playlist.epgUrls, ['https://example.com/epg.xml']);
    });

    test('decodes latin-1 playlists so accents survive', () async {
      final bytes = latin1.encode(
        '#EXTM3U\n#EXTINF:-1 group-title="Cine",Película\n'
        'https://example.com/live/cine.m3u8\n',
      );
      final playlist = await _loader(http.Response.bytes(bytes, 200))
          .load('https://example.com/list.m3u');
      expect(playlist.entries.single.name, 'Película');
    });

    test('accepts a gzipped playlist', () async {
      final playlist = await _loader(
        http.Response.bytes(gzip.encode(utf8.encode(_text)), 200),
      ).load('https://example.com/list.m3u.gz');
      expect(playlist.entries, hasLength(2));
    });

    test('rejects non-http urls without touching the network', () async {
      var called = false;
      final loader = M3uPlaylistLoader(
        client: MockClient((_) async {
          called = true;
          return http.Response(_text, 200);
        }),
      );
      await expectLater(
        loader.load('ftp://example.com/list.m3u'),
        throwsA(
          isA<M3uLoadFailure>().having(
            (f) => f.kind,
            'kind',
            M3uLoadFailureKind.invalidUrl,
          ),
        ),
      );
      expect(called, isFalse);
    });

    test('maps 401 and 500 without leaking the url', () async {
      for (final (status, kind) in [
        (401, M3uLoadFailureKind.unauthorized),
        (500, M3uLoadFailureKind.serverError),
      ]) {
        await expectLater(
          _loader(http.Response('nope', status))
              .load('https://example.com/list.m3u?token=secret'),
          throwsA(
            isA<M3uLoadFailure>()
                .having((f) => f.kind, 'kind', kind)
                .having((f) => f.toString(), 'text', isNot(contains('secret'))),
          ),
        );
      }
    });

    test('html instead of a playlist is not a playlist', () async {
      await expectLater(
        _loader(http.Response('<html><body>login</body></html>', 200))
            .load('https://example.com/list.m3u'),
        throwsA(
          isA<M3uLoadFailure>().having(
            (f) => f.kind,
            'kind',
            M3uLoadFailureKind.notPlaylist,
          ),
        ),
      );
    });

    test('an empty playlist is its own failure', () async {
      await expectLater(
        _loader(http.Response('#EXTM3U\n', 200))
            .load('https://example.com/list.m3u'),
        throwsA(
          isA<M3uLoadFailure>().having(
            (f) => f.kind,
            'kind',
            M3uLoadFailureKind.empty,
          ),
        ),
      );
    });
  });

  group('parseXmltv', () {
    test('parses programmes, entities and timezone offsets', () {
      final now = DateTime.utc(2026, 12, 23, 12);
      final guide = parseXmltv('''
<?xml version="1.0" encoding="UTF-8"?>
<tv>
<channel id="nova.es"><display-name>Nova</display-name></channel>
<programme start="20261223113000 +0000" stop="20261223123000 +0000" channel="nova.es">
<title>Partido &amp; análisis</title><desc>En directo</desc>
</programme>
<programme start="20261220000000 +0000" stop="20261220010000 +0000" channel="nova.es">
<title>Old</title>
</programme>
<programme start="broken" stop="20261223123000 +0000" channel="nova.es">
<title>Broken</title>
</programme>
</tv>''', now: now);
      final programmes = guide.programmesFor(['NOVA.ES']);
      expect(programmes, hasLength(1));
      expect(programmes.single.title, 'Partido & análisis');
      expect(programmes.single.isOnAt(now), isTrue);
    });
  });

  group('M3uCatalogRepository', () {
    test('shares one playlist load across sections', () async {
      var loads = 0;
      final repo = M3uCatalogRepository(
        playlistUrl: 'https://example.com/list.m3u',
        loadPlaylist: (_) async {
          loads++;
          return M3uPlaylist.parse(_text);
        },
        loadGuide: (_) async => EpgGuide.empty,
      );
      expect(await repo.liveChannels(), hasLength(1));
      expect(await repo.movies(), hasLength(1));
      expect(await repo.series(), isEmpty);
      expect(loads, 1);
      final movie = (await repo.movies()).single;
      expect(repo.movieUrl(movie), 'https://example.com/movie/user/pass/1.mp4');
    });

    test('manual epg url wins over the header one', () async {
      List<String>? asked;
      final repo = M3uCatalogRepository(
        playlistUrl: 'https://example.com/list.m3u',
        epgUrl: 'https://example.com/manual.xml',
        loadPlaylist: (_) async => M3uPlaylist.parse(_text),
        loadGuide: (urls) async {
          asked = urls;
          return EpgGuide.empty;
        },
      );
      await repo.liveGuide();
      expect(asked, ['https://example.com/manual.xml']);
    });

    test('a broken guide never blocks the catalog', () async {
      final repo = M3uCatalogRepository(
        playlistUrl: 'https://example.com/list.m3u',
        loadPlaylist: (_) async => M3uPlaylist.parse(_text),
        loadGuide: (_) async => throw Exception('boom'),
      );
      expect((await repo.liveGuide()).isEmpty, isTrue);
      expect(await repo.liveChannels(), hasLength(1));
    });

    test('a failed load can be retried', () async {
      var attempts = 0;
      final repo = M3uCatalogRepository(
        playlistUrl: 'https://example.com/list.m3u',
        loadPlaylist: (_) async {
          attempts++;
          if (attempts == 1) throw Exception('down');
          return M3uPlaylist.parse(_text);
        },
        loadGuide: (_) async => EpgGuide.empty,
      );
      await expectLater(repo.liveChannels(), throwsException);
      expect(await repo.liveChannels(), hasLength(1));
    });

    test('channel guides reuse the guide already downloaded', () async {
      var downloads = 0;
      final start = DateTime.utc(2026, 12, 23, 12);
      final repo = M3uCatalogRepository(
        playlistUrl: 'https://example.com/list.m3u',
        loadPlaylist: (_) async => M3uPlaylist.parse(_text),
        loadGuide: (_) async {
          downloads++;
          return EpgGuide({
            'nova.es': [
              EpgProgramme(
                channelId: 'nova.es',
                title: 'Partido $downloads',
                start: start,
                end: start.add(const Duration(hours: 1)),
              ),
            ],
          });
        },
      );
      final nova = (await repo.liveChannels()).single;
      final unlisted = LiveChannel(id: 2, title: 'Sin guía');

      await repo.liveGuide();
      expect((await repo.channelGuide(nova)).single.title, 'Partido 1');
      expect(await repo.channelGuide(unlisted), isEmpty);
      expect(downloads, 1);

      // The scheduled refresh still downloads, and channels follow it.
      await repo.liveGuide();
      expect((await repo.channelGuide(nova)).single.title, 'Partido 2');
      expect(downloads, 2);
    });

    test('simultaneous guide requests share one download', () async {
      var downloads = 0;
      final repo = M3uCatalogRepository(
        playlistUrl: 'https://example.com/list.m3u',
        loadPlaylist: (_) async => M3uPlaylist.parse(_text),
        loadGuide: (_) async {
          downloads++;
          return EpgGuide.empty;
        },
      );
      await Future.wait([repo.liveGuide(), repo.liveGuide()]);
      expect(downloads, 1);

      // An empty guide is not kept, so the next request retries.
      await repo.liveGuide();
      expect(downloads, 2);
    });
  });

  group('M3uPlaylistHandoff', () {
    late int downloads;
    late M3uPlaylistHandoff handoff;

    setUp(() {
      downloads = 0;
      handoff = M3uPlaylistHandoff(
        load: (_) async {
          downloads++;
          return M3uPlaylist.parse(_text);
        },
      );
    });

    test('reuses the validated playlist once, then downloads', () async {
      await handoff.validate('https://example.com/list.m3u');
      await handoff.load('https://example.com/list.m3u');
      expect(downloads, 1);
      await handoff.load('https://example.com/list.m3u');
      expect(downloads, 2);
    });

    test('never serves the playlist of another url', () async {
      await handoff.validate('https://example.com/list.m3u');
      await handoff.load('https://example.com/other.m3u');
      expect(downloads, 2);
    });
  });
}
