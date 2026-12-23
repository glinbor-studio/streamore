import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/data/xtream_mappers.dart';
import 'package:xtream_code_client/xtream_code_client.dart' as x;

void main() {
  test('categories drop entries without id or name', () {
    final result = XtreamMappers.categories(const [
      x.Category(categoryId: 1, categoryName: ' News '),
      x.Category(categoryId: 2),
      x.Category(categoryName: 'No id'),
    ]);
    expect(result, hasLength(1));
    expect(result.single.name, 'News');
  });

  test('live channels are mapped and nameless ones get a fallback', () {
    final result = XtreamMappers.live(const [
      x.LiveStreamItem(
        streamId: 5,
        name: 'One',
        streamIcon: 'http://a/b.png',
        epgChannelId: ' one.es ',
      ),
      x.LiveStreamItem(streamId: 6),
      x.LiveStreamItem(name: 'No id'),
    ]);
    expect(result.map((c) => c.title), ['One', 'Canal 6']);
    expect(result.first.logoUrl, 'http://a/b.png');
    expect(result.first.epgChannelId, 'one.es');
  });

  test('live channels keep every category, without repeats', () {
    final result = XtreamMappers.live(const [
      x.LiveStreamItem(
        streamId: 5,
        name: 'Gol Mundo',
        categoryId: 2,
        categoryIds: [2, 4, 4],
      ),
      x.LiveStreamItem(streamId: 6, name: 'Mundo', categoryIds: [4, 7]),
      x.LiveStreamItem(streamId: 7, name: 'Libre'),
    ]);

    expect(result[0].categoryId, 2);
    expect(result[0].categoryIds, [2, 4]);
    expect(result[1].categoryId, 4);
    expect(result[1].categoryIds, [4, 7]);
    expect(result[2].categoryId, isNull);
    expect(result[2].categoryIds, isEmpty);
  });

  test('movies use container extension and category fallback', () {
    final result = XtreamMappers.movies(const [
      x.VodItem(
        streamId: 9,
        name: 'Film',
        containerExtension: 'mkv',
        categoryIds: [4],
      ),
    ]);
    expect(result.single.extension, 'mkv');
    expect(result.single.categoryId, 4);
  });

  test('catalog dates are mapped from the provider', () {
    final added = DateTime.utc(2024, 3, 2);
    final movie = XtreamMappers.movies(const [
      x.VodItem(streamId: 1, name: 'Film'),
    ]).single;
    final datedMovie = XtreamMappers.movies([
      x.VodItem(streamId: 2, name: 'Dated film', added: added),
    ]).single;
    final series = XtreamMappers.series([
      x.SeriesItem(seriesId: 3, name: 'Dated show', lastModified: added),
    ]).single;

    expect(movie.addedAt, isNull);
    expect(datedMovie.addedAt, added);
    expect(series.addedAt, added);
  });

  test('series detail groups and sorts episodes by season', () {
    final series = XtreamMappers.series(const [
      x.SeriesItem(seriesId: 1, name: 'Show'),
    ]).single;
    final detail = XtreamMappers.seriesDetail(
      series,
      const x.SeriesInfo(
        seasons: null,
        info: x.SeriesDetails(),
        episodes: {
          '1': [
            x.Episode(id: 12, episodeNum: 2, title: 'B', info: x.EpisodeInfo()),
            x.Episode(id: 11, episodeNum: 1, title: 'A', info: x.EpisodeInfo()),
          ],
          '2': [
            x.Episode(id: 21, episodeNum: 1, title: 'C', info: x.EpisodeInfo()),
          ],
        },
      ),
    );
    expect(detail.seasons, [1, 2]);
    expect(detail.episodesBySeason[1]!.map((e) => e.title), ['A', 'B']);
  });

  test('xmltv guide is indexed, pruned, sorted and base64 titles decoded', () {
    final now = DateTime.utc(2026, 12, 22, 20, 30);
    x.EpgLiteProgramme row(
      String channel,
      String title,
      DateTime start,
      DateTime end,
    ) => x.EpgLiteProgramme(
      channelId: channel,
      title: title,
      start: start,
      stop: end,
    );
    final guide = XtreamMappers.epgGuide(
      x.EpgLite(
        channels: const [],
        programmes: [
          row(
            'la1.es',
            'Después',
            DateTime.utc(2026, 12, 22, 21),
            DateTime.utc(2026, 12, 22, 22),
          ),
          // "Telediario" in base64, as some providers send it.
          row(
            'la1.es',
            'VGVsZWRpYXJpbw==',
            DateTime.utc(2026, 12, 22, 20),
            DateTime.utc(2026, 12, 22, 21),
          ),
          row(
            'la1.es',
            'Viejo',
            DateTime.utc(2026, 12, 20, 20),
            DateTime.utc(2026, 12, 20, 21),
          ),
          row(
            'la1.es',
            'Lejano',
            DateTime.utc(2026, 12, 30, 20),
            DateTime.utc(2026, 12, 30, 21),
          ),
          row(
            '',
            'Sin canal',
            DateTime.utc(2026, 12, 22, 20),
            DateTime.utc(2026, 12, 22, 21),
          ),
          const x.EpgLiteProgramme(channelId: 'la1.es', title: 'Sin fechas'),
        ],
      ),
      now: now,
    );

    expect(guide.currentFor(['la1.es'], now)?.title, 'Telediario');
    expect(guide.programmesFor(['la1.es']).map((p) => p.title), [
      'Telediario',
      'Después',
    ]);
  });

  test('the short EPG is sorted, decoded and drops broken rows', () {
    final programmes = XtreamMappers.shortEpg(
      x.ChannelEpg(
        epgListings: [
          x.EpgListing(
            // "Después" in base64, as get_short_epg usually sends it.
            title: 'RGVzcHXDqXM=',
            start: DateTime.utc(2026, 12, 22, 21),
            end: DateTime.utc(2026, 12, 22, 22),
          ),
          x.EpgListing(
            title: 'VGVsZWRpYXJpbw==',
            description: 'Tm90aWNpYXM=',
            startTimestamp: DateTime.utc(2026, 12, 22, 20),
            stopTimestamp: DateTime.utc(2026, 12, 22, 21),
          ),
          const x.EpgListing(title: 'Sin fechas'),
          x.EpgListing(
            title: 'Al revés',
            start: DateTime.utc(2026, 12, 22, 22),
            end: DateTime.utc(2026, 12, 22, 21),
          ),
        ],
      ),
      channelId: 'la1.es',
    );

    expect(programmes.map((p) => p.title), ['Telediario', 'Después']);
    expect(programmes.first.description, 'Noticias');
    expect(programmes.first.channelId, 'la1.es');
  });
}
