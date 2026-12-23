import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';

void main() {
  final repo = DemoCatalogRepository(
    () => File('assets/demo/demo.json').readAsString(),
  );

  test('every section has categories and items', () async {
    expect(await repo.liveCategories(), isNotEmpty);
    expect(await repo.liveChannels(), isNotEmpty);
    expect(await repo.movieCategories(), isNotEmpty);
    expect(await repo.movies(), isNotEmpty);
    expect(await repo.seriesCategories(), isNotEmpty);
    expect(await repo.series(), isNotEmpty);
  });

  test('items belong to existing categories', () async {
    final cats = (await repo.movieCategories()).map((c) => c.id).toSet();
    final movies = await repo.movies();
    expect(movies.every((m) => cats.contains(m.categoryId)), isTrue);
  });

  test('live channels keep their categories, one in two of them', () async {
    final cats = (await repo.liveCategories()).map((c) => c.id).toSet();
    final channels = await repo.liveChannels();

    expect(channels.every((c) => c.categoryIds.every(cats.contains)), isTrue);
    // Metro en directo sits in Noticias and Documentales, so hiding
    // one of them keeps it visible in Demo Mode screenshots.
    final metro = channels.firstWhere((c) => c.title == 'Metro en directo');
    expect(metro.categoryIds, containsAll(<int>[1, 6]));
  });

  test('series detail returns seasons with ordered episodes', () async {
    final first = (await repo.series()).first;
    final detail = await repo.seriesDetail(first);
    expect(detail.seasons, isNotEmpty);
    final episodes = detail.episodesBySeason[detail.seasons.first]!;
    expect(episodes, isNotEmpty);
    expect(repo.episodeUrl(episodes.first), startsWith('https://'));
  });

  test('the demo guide has a current programme per channel', () async {
    final channels = await repo.liveChannels();
    final guide = await repo.liveGuide();
    final now = DateTime.now();

    for (final channel in channels) {
      expect(
        guide.currentFor([channel.epgChannelId], now),
        isNotNull,
        reason: channel.title,
      );
    }
  });

  test('the demo channel guide has now, next and a description', () async {
    final channel = (await repo.liveChannels()).first;
    final programmes = await repo.channelGuide(channel);
    final now = DateTime.now();

    expect(programmes.length, greaterThanOrEqualTo(3));
    expect(programmes.first.isOnAt(now), isTrue);
    expect(programmes.first.description, isNotNull);
    // Now, next and upcoming are different programmes, like a real guide.
    expect(programmes.map((p) => p.title).toSet(), hasLength(4));
  });

  test('movies expose a playback url', () async {
    final movie = (await repo.movies()).first;
    expect(repo.movieUrl(movie), startsWith('https://'));
  });
}
