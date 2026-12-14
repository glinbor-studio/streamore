import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/presentation/playback_targets.dart';
import 'package:streamora/features/player/domain/playback.dart';

void main() {
  final repo = DemoCatalogRepository(
    () => Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
  );

  test('movie target uses the repository url and a progress key', () async {
    final movie = (await repo.movies()).first;
    final target = movieTarget(repo, movie);
    expect(target.kind, PlaybackKind.movie);
    expect(target.url, startsWith('https://'));
    expect(target.progressKey, 'movie:${movie.id}');
  });

  test('episode target queues every later episode in order', () async {
    final series = (await repo.series()).first;
    final detail = await repo.seriesDetail(series);
    final ordered = [
      for (final s in detail.seasons) ...detail.episodesBySeason[s]!,
    ];
    final target = episodeTarget(repo, detail, ordered.first);
    expect(target.upNext, hasLength(ordered.length - 1));
    expect(target.upNext.first.id, ordered[1].id);
    expect(target.seriesId, series.id);
    expect(target.previous, isNull);

    final middle = episodeTarget(repo, detail, ordered[1]);
    expect(middle.previous?.id, ordered[0].id);
    expect(middle.upNext.first.id, ordered[2].id);

    final last = episodeTarget(repo, detail, ordered.last);
    expect(last.upNext, isEmpty);
    expect(last.previous?.id, ordered[ordered.length - 2].id);
  });

  test('skip buttons keep working after several jumps', () async {
    final series = (await repo.series()).first;
    final detail = await repo.seriesDetail(series);
    final ordered = [
      for (final s in detail.seasons) ...detail.episodesBySeason[s]!,
    ];
    expect(ordered.length, greaterThanOrEqualTo(4));

    var current = episodeTarget(repo, detail, ordered.first);
    for (var i = 1; i < ordered.length; i++) {
      expect(current.upNext, isNotEmpty);
      current = current.upNext.first;
      expect(current.id, ordered[i].id);
      expect(current.previous?.id, ordered[i - 1].id);
    }
    expect(current.upNext, isEmpty);

    for (var i = ordered.length - 2; i >= 0; i--) {
      expect(current.previous, isNotNull);
      current = current.previous!;
      expect(current.id, ordered[i].id);
      expect(current.upNext.first.id, ordered[i + 1].id);
    }
    expect(current.previous, isNull);
  });

  test('playback queue hands media_kit every episode in order', () async {
    final series = (await repo.series()).first;
    final detail = await repo.seriesDetail(series);
    final ordered = [
      for (final s in detail.seasons) ...detail.episodesBySeason[s]!,
    ];
    final ids = ordered.map((e) => e.id).toList();

    for (final episode in ordered) {
      final target = episodeTarget(repo, detail, episode);
      expect(playbackQueue(target).map((t) => t.id).toList(), ids);
    }

    final movie = movieTarget(repo, (await repo.movies()).first);
    expect(playbackQueue(movie), [movie]);
  });

  test('live target has no progress', () async {
    final channel = (await repo.liveChannels()).first;
    expect(liveTarget(repo, channel).progressKey, isNull);
  });
}
