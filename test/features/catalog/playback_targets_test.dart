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

  test('zapping walks the source list and wraps around', () async {
    final channels = await repo.liveChannels();
    expect(channels.length, greaterThanOrEqualTo(3));
    final first = liveTarget(repo, channels.first, channels: channels);
    expect(first.canZap, isTrue);
    expect(first.channelList.map((c) => c.id), channels.map((c) => c.id));
    expect(zapTarget(first, 1)?.id, channels[1].id);
    // Backwards from the first wraps to the last, and forwards again.
    final last = zapTarget(first, -1)!;
    expect(last.id, channels.last.id);
    expect(zapTarget(last, 1)?.id, channels.first.id);
    // The queue stays a single stream: no playlist of channels.
    expect(playbackQueue(first), [first]);
  });

  test('no source list, nowhere to zap', () async {
    final channel = (await repo.liveChannels()).first;
    final target = liveTarget(repo, channel);
    expect(target.canZap, isFalse);
    expect(zapTarget(target, 1), isNull);
  });

  test('zapping reports the channel it starts', () async {
    final channels = await repo.liveChannels();
    final played = <int>[];
    final target = liveTarget(
      repo,
      channels.first,
      channels: channels,
      onPlayed: (c) => played.add(c.id),
    );
    final next = zapTarget(target, 1)!;
    next.onChannelPlayed?.call(next);
    expect(played, [channels[1].id]);
  });
}
