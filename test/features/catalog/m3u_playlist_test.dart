import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/domain/m3u_catalog.dart';
import 'package:streamora/features/catalog/domain/m3u_playlist.dart';

const _playlist = '''
#EXTM3U url-tvg="https://example.com/epg.xml.gz" x-tvg-url="https://example.com/extra.xml"
#EXTINF:-1 tvg-id="nova.deportes" tvg-logo="https://example.com/logo.png" group-title="Deportes",Nova Deportes 1
https://example.com/live/nova1.m3u8
#EXTINF:-1 group-title="Cine",Cine Aurora
https://example.com/live/cine.m3u8
#EXTINF:-1 type="movie" group-title="Acción" tvg-logo="https://example.com/poster.jpg",La gran aventura (2024)
https://example.com/vod/aventura.mp4
#EXTINF:-1 group-title="Drama",El faro (2023)
https://example.com/movie/user/pass/12345.mp4
#EXTINF:-1 group-title="Series ES",Puerto azul S01E01
https://example.com/series/user/pass/9001.mkv
#EXTINF:-1 group-title="Series ES",Puerto azul S01E02
https://example.com/series/user/pass/9002.mkv
#EXTINF:-1 group-title="Series ES",Puerto azul S02E01
https://example.com/vod/puerto-azul-201.mkv
''';

void main() {
  group('M3uPlaylist.parse', () {
    test('parses header EPG urls and entries with attributes', () {
      final playlist = M3uPlaylist.parse(_playlist);
      expect(playlist.epgUrls, [
        'https://example.com/epg.xml.gz',
        'https://example.com/extra.xml',
      ]);
      expect(playlist.entries, hasLength(7));
      final first = playlist.entries.first;
      expect(first.name, 'Nova Deportes 1');
      expect(first.tvgId, 'nova.deportes');
      expect(first.logoUrl, 'https://example.com/logo.png');
      expect(first.groups, ['Deportes']);
    });

    test('tolerates BOM, CRLF, broken entries and unknown tags', () {
      final playlist = M3uPlaylist.parse(
        '\uFEFF#EXTM3U\r\n'
        '#EXTINF:-1 group-title="Noticias",Aurora 24\r\n'
        '#EXTVLCOPT:http-user-agent=Whatever\r\n'
        'https://example.com/live/aurora.m3u8\r\n'
        '#EXTINF:-1,Broken without url\r\n'
        '#EXTINF:-1 group-title="Noticias",Mundo hoy\r\n'
        'https://example.com/live/mundo.m3u8\r\n'
        'not a url line\r\n',
      );
      expect(playlist.entries.map((e) => e.name), ['Aurora 24', 'Mundo hoy']);
    });

    test('resolves relative urls against the playlist url', () {
      final playlist = M3uPlaylist.parse(
        '#EXTM3U\n#EXTINF:-1,Local\nstreams/local.m3u8\n',
        base: Uri.parse('https://example.com/lists/main.m3u'),
      );
      expect(
        playlist.entries.single.url,
        'https://example.com/lists/streams/local.m3u8',
      );
    });

    test('splits several groups and reads EXTGRP', () {
      final playlist = M3uPlaylist.parse(
        '#EXTM3U\n'
        '#EXTINF:-1 group-title="Deportes;Internacional",Gol Mundo\n'
        'https://example.com/live/gol.m3u8\n'
        '#EXTINF:-1,Música total\n'
        '#EXTGRP:Música\n'
        'https://example.com/live/musica.m3u8\n',
      );
      expect(playlist.entries.first.groups, ['Deportes', 'Internacional']);
      expect(playlist.entries.last.groups, ['Música']);
    });

    test('a plain url list without EXTINF still yields entries', () {
      final playlist = M3uPlaylist.parse(
        'https://example.com/live/one.m3u8\n'
        'https://example.com/live/two.m3u8\n',
      );
      expect(playlist.entries, hasLength(2));
    });

    test('non-http playback urls are dropped', () {
      final playlist = M3uPlaylist.parse(
        '#EXTM3U\n#EXTINF:-1,Old\nrtmp://example.com/live/old\n'
        '#EXTINF:-1,New\nhttps://example.com/live/new.m3u8\n',
      );
      expect(playlist.entries.map((e) => e.name), ['New']);
    });
  });

  group('classification by strong signals only', () {
    test('type, /movie/, /series/ and SxxExx classify; group does not', () {
      final catalog = buildM3uCatalog(M3uPlaylist.parse(_playlist));
      expect(catalog.liveChannels.map((c) => c.title), [
        'Nova Deportes 1',
        'Cine Aurora',
      ]);
      expect(catalog.movies.map((m) => m.title), [
        'La gran aventura (2024)',
        'El faro (2023)',
      ]);
      expect(catalog.series.map((s) => s.title), ['Puerto azul']);
    });

    test('explicit live type wins over a /movie/ url', () {
      final catalog = buildM3uCatalog(
        M3uPlaylist.parse(
          '#EXTM3U\n#EXTINF:-1 type="live" group-title="Cine",Cine 24h\n'
          'https://example.com/movie/cine24.m3u8\n',
        ),
      );
      expect(catalog.liveChannels.single.title, 'Cine 24h');
      expect(catalog.movies, isEmpty);
    });

    test('an mp4 extension alone does not make a movie', () {
      final catalog = buildM3uCatalog(
        M3uPlaylist.parse(
          '#EXTM3U\n#EXTINF:-1 group-title="Varios",Grabación\n'
          'https://example.com/files/grabacion.mp4\n',
        ),
      );
      expect(catalog.liveChannels, hasLength(1));
      expect(catalog.movies, isEmpty);
    });
  });

  group('buildM3uCatalog', () {
    test('categories keep appearance order per section', () {
      final catalog = buildM3uCatalog(M3uPlaylist.parse(_playlist));
      expect(catalog.liveCategories.map((c) => c.name), ['Deportes', 'Cine']);
      expect(catalog.movieCategories.map((c) => c.name), ['Acción', 'Drama']);
      expect(catalog.seriesCategories.map((c) => c.name), ['Series ES']);
    });

    test('series episodes group by cleaned title with seasons', () {
      final catalog = buildM3uCatalog(M3uPlaylist.parse(_playlist));
      final detail = catalog.seriesDetail(catalog.series.single);
      expect(detail.seasons, [1, 2]);
      expect(detail.episodesBySeason[1]!.map((e) => e.number), [1, 2]);
      expect(detail.episodesBySeason[2]!.single.number, 1);
    });

    test('tvg-season and tvg-episode group without SxxExx', () {
      final catalog = buildM3uCatalog(
        M3uPlaylist.parse(
          '#EXTM3U\n'
          '#EXTINF:-1 type="series" tvg-season="1" tvg-episode="3" '
          'serie-title="La bahía",Capítulo tres\n'
          'https://example.com/vod/bahia3.mkv\n',
        ),
      );
      expect(catalog.series.single.title, 'La bahía');
      final detail = catalog.seriesDetail(catalog.series.single);
      expect(detail.episodesBySeason[1]!.single.number, 3);
    });

    test('movies carry poster, year and direct url', () {
      final catalog = buildM3uCatalog(M3uPlaylist.parse(_playlist));
      final movie = catalog.movies.first;
      expect(movie.posterUrl, 'https://example.com/poster.jpg');
      expect(movie.year, '2024');
      expect(movie.directUrl, 'https://example.com/vod/aventura.mp4');
    });

    test('live channels carry tvg-id as guide id and every group', () {
      final catalog = buildM3uCatalog(
        M3uPlaylist.parse(
          '#EXTM3U\n'
          '#EXTINF:-1 tvg-id="gol.es" group-title="Deportes;Internacional", '
          'Gol Mundo\n'
          'https://example.com/live/gol.m3u8\n',
        ),
      );
      final channel = catalog.liveChannels.single;
      expect(channel.epgChannelId, 'gol.es');
      expect(channel.categoryIds, hasLength(2));
      expect(catalog.liveCategories.map((c) => c.name), [
        'Deportes',
        'Internacional',
      ]);
    });

    test('ids are stable when the playlist order changes', () {
      final forward = buildM3uCatalog(M3uPlaylist.parse(_playlist));
      final lines = _playlist.trim().split('\n');
      final reversed = buildM3uCatalog(
        M3uPlaylist.parse(
          [
            lines.first,
            for (var i = lines.length - 2; i >= 1; i -= 2) ...[
              lines[i],
              lines[i + 1],
            ],
          ].join('\n'),
        ),
      );
      expect(
        reversed.liveChannels.map((c) => c.id).toSet(),
        forward.liveChannels.map((c) => c.id).toSet(),
      );
      expect(
        reversed.movies.map((m) => m.id).toSet(),
        forward.movies.map((m) => m.id).toSet(),
      );
      expect(reversed.series.single.id, forward.series.single.id);
      expect(
        reversed.liveCategories.map((c) => c.id).toSet(),
        forward.liveCategories.map((c) => c.id).toSet(),
      );
    });

    test('duplicate titles keep distinct deterministic ids', () {
      const text =
          '#EXTM3U\n'
          '#EXTINF:-1 group-title="Deportes",Nova Deportes 1\n'
          'https://example.com/live/nova-hd.m3u8\n'
          '#EXTINF:-1 group-title="Deportes",Nova Deportes 1\n'
          'https://example.com/live/nova-sd.m3u8\n';
      final first = buildM3uCatalog(M3uPlaylist.parse(text));
      final second = buildM3uCatalog(M3uPlaylist.parse(text));
      expect(first.liveChannels.map((c) => c.id).toSet(), hasLength(2));
      expect(
        second.liveChannels.map((c) => c.id),
        first.liveChannels.map((c) => c.id),
      );
    });
  });
}
