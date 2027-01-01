import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/media.dart';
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

  test('the player gets clean titles, without quality tags or year', () async {
    final movie = (await repo.movies()).first;
    final tagged = Movie(
      id: movie.id,
      title: '[4K] Sintel (2010)',
      directUrl: movie.directUrl,
    );
    expect(movieTarget(repo, tagged).title, 'Sintel');

    final series = (await repo.series()).first;
    final detail = await repo.seriesDetail(series);
    final taggedDetail = SeriesDetail(
      series: Series(id: series.id, title: 'Big Show 4K (2021)'),
      episodesBySeason: detail.episodesBySeason,
    );
    final first =
        taggedDetail.episodesBySeason[taggedDetail.seasons.first]!.first;
    final target = episodeTarget(repo, taggedDetail, first);
    expect(target.title, 'Big Show');
    expect(target.upNext.first.title, 'Big Show');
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
    final first = liveTarget(
      repo,
      channels.first,
      groups: [
        for (final c in channels) CopyGroup([c]),
      ],
    );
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

  test('asking canZap never builds the channel list', () {
    // The player asks canZap several times per build, and every copy
    // or channel it switches to is a new target. From a reminder the
    // source list is every channel of the provider: building it to
    // answer blocked the main thread until Android showed the
    // not-responding dialog.
    final counting = _CountingRepository();
    final channels = [
      for (var i = 0; i < 300; i++)
        LiveChannel(id: i, title: 'Channel $i', directUrl: 'demo'),
    ];
    final target = liveTarget(
      counting,
      channels.first,
      groups: [
        CopyGroup(channels.take(2).toList()),
        for (final c in channels.skip(2)) CopyGroup([c]),
      ],
    );
    final copies = target.sourceCopies;
    final before = counting.liveUrlCalls;
    for (final copy in [target, ...copies]) {
      expect(copy.canZap, isTrue);
    }
    expect(counting.liveUrlCalls, before);

    // Zapping does need the list: built once, then remembered.
    expect(target.channelList, hasLength(299));
    expect(zapTarget(target, 1)?.id, 2);
    expect(counting.liveUrlCalls, before + 299);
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
      groups: [
        for (final c in channels) CopyGroup([c]),
      ],
      onPlayed: (c) => played.add(c.id),
    );
    final next = zapTarget(target, 1)!;
    next.onChannelPlayed?.call(next);
    expect(played, [channels[1].id]);
  });

  test('live targets carry every copy guide id and guide loaders', () {
    final best = LiveChannel(
      id: 1,
      title: 'Nova 1 4K',
      directUrl: 'demo',
      epgChannelId: 'nova-4k.es',
    );
    final copy = LiveChannel(
      id: 2,
      title: 'Nova 1 HD',
      directUrl: 'demo',
      epgChannelId: 'nova.es',
    );
    final other = LiveChannel(
      id: 3,
      title: 'Aurora HD',
      directUrl: 'demo',
      epgChannelId: 'aurora.es',
    );
    // The picked copy stands in for its group in the zapping list,
    // but the guide still tries every copy, best quality first.
    final target = liveTarget(
      repo,
      copy,
      groups: [
        CopyGroup([best, copy]),
        CopyGroup([other]),
      ],
    );

    expect(target.id, copy.id);
    expect(target.epgChannelIds, ['nova-4k.es', 'nova.es']);
    expect(target.channelList.map((c) => c.id), [copy.id, other.id]);
    expect(target.channelList.last.epgChannelIds, ['aurora.es']);
    expect(target.epgGuideLoader, isNotNull);
    expect(target.shortEpgLoader, isNotNull);
  });

  test('a lone live channel still carries its guide', () async {
    final channel = (await repo.liveChannels()).first;
    final target = liveTarget(repo, channel);

    expect(target.epgChannelIds, [channel.epgChannelId]);
    expect(target.shortEpgLoader, isNotNull);
    final programmes = await target.shortEpgLoader!();
    expect(programmes, isNotEmpty);
    expect(target.sourceGroupId, channel.id);
    expect(target.sourceCopies.map((c) => c.id), [channel.id]);
  });

  group('source failover targets', () {
    final uhd = LiveChannel(id: 1, title: 'Nova 1 4K', directUrl: 'demo');
    final fhd = LiveChannel(id: 2, title: 'Nova 1 Full HD', directUrl: 'demo');
    final hd = LiveChannel(id: 3, title: 'Nova 1 HD', directUrl: 'demo');
    final otherBest = LiveChannel(
      id: 4,
      title: 'Aurora Full HD',
      directUrl: 'demo',
    );
    final otherHd = LiveChannel(id: 5, title: 'Aurora HD', directUrl: 'demo');
    final groups = [
      CopyGroup([uhd, fhd, hd]),
      CopyGroup([otherBest, otherHd]),
    ];

    test('copies ride in trial order from the remembered copy', () {
      final target = liveTarget(
        repo,
        hd,
        groups: groups,
        rememberedCopyIds: const {1: 3, 4: 5},
      );

      expect(target.sourceGroupId, 1);
      expect(target.rememberedSource, isTrue);
      expect(target.manualSource, isFalse);
      expect(target.sourceCopies.map((c) => c.id), [3, 1, 2]);
      expect(target.sourceCopies.map((c) => c.subtitle), [
        'HD',
        '4K',
        'Full HD',
      ]);
      expect(target.sourceCopies.map((c) => c.rememberedSource), [
        true,
        false,
        false,
      ]);
      // Every copy knows the same trial order and group.
      expect(target.sourceCopies[1].sourceCopies.map((c) => c.id), [3, 1, 2]);
      expect(target.sourceCopies[1].sourceGroupId, 1);
    });

    test('a manual pick leads, then the remembered copy, then quality', () {
      final target = liveTarget(
        repo,
        fhd,
        groups: groups,
        manual: true,
        rememberedCopyIds: const {1: 3},
      );

      expect(target.manualSource, isTrue);
      expect(target.rememberedSource, isFalse);
      expect(target.sourceCopies.map((c) => c.id), [2, 3, 1]);
      expect(target.sourceCopies.map((c) => c.manualSource), [
        true,
        false,
        false,
      ]);
    });

    test('zapping recognises the group of a failover copy', () {
      final target = liveTarget(
        repo,
        uhd,
        groups: groups,
        rememberedCopyIds: const {4: 5},
      );
      final failoverCopy = target.sourceCopies[1];
      expect(failoverCopy.id, 2);

      // The list representative is the anchor copy, not the failover
      // one, and the other group is represented by its remembered
      // copy.
      expect(failoverCopy.channelList.map((c) => c.id), [1, 5]);
      expect(zapTarget(failoverCopy, 1)?.id, 5);
      expect(zapTarget(failoverCopy, -1)?.id, 5);
      final other = zapTarget(failoverCopy, 1)!;
      expect(other.rememberedSource, isTrue);
      expect(other.sourceCopies.map((c) => c.id), [5, 4]);
      // Zapping back lands on the group representative again.
      expect(zapTarget(other, 1)?.id, 1);
    });

    test('confirmed and forgotten callbacks carry group and copy', () {
      final confirmed = <(int, int)>[];
      final forgotten = <(int, int)>[];
      final target = liveTarget(
        repo,
        hd,
        groups: groups,
        rememberedCopyIds: const {1: 3},
        onSourceConfirmed: (group, copy) => confirmed.add((group, copy)),
        onSourceForgotten: (group, copy) => forgotten.add((group, copy)),
      );

      target.onSourceForgotten?.call(target);
      final next = target.sourceCopies[1];
      next.onSourceConfirmed?.call(next);

      expect(forgotten, [(1, 3)]);
      expect(confirmed, [(1, 1)]);
    });

    test('copy targets are built lazily', () {
      final counting = _CountingRepository();
      final target = liveTarget(counting, uhd, groups: groups);
      expect(counting.liveUrlCalls, 1);

      expect(target.sourceCopies, hasLength(3));
      expect(counting.liveUrlCalls, greaterThan(1));
    });
  });
}

class _CountingRepository extends DemoCatalogRepository {
  new()
    : super(
        () =>
            Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
      );

  int liveUrlCalls = 0;

  @override
  String liveUrl(LiveChannel channel) {
    liveUrlCalls++;
    return super.liveUrl(channel);
  }
}
