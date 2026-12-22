import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/catalog_repository.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/player/domain/playback.dart';

/// Opens the player for [target].
void play(BuildContext context, PlaybackTarget target) =>
    context.push('/player', extra: target);

/// Target for a live [channel], zapping through [groups].
///
/// [groups] is the list the user entered from, in visible order and
/// including [channel]'s group; without it there is nowhere to zap
/// to. The picked copy stands in for its group in that list, while
/// the guide still tries the `epg_channel_id` of every copy, best
/// quality first. [guide] is the guide already downloaded in Live,
/// when there is one, so the player line paints without waiting.
/// [onPlayed] hears about every channel zapping starts, so recents
/// follow the zap. Titles are the clean card names, the quality rides
/// in the subtitle and the logo in the image, for the channel panel.
PlaybackTarget liveTarget(
  CatalogRepository repo,
  LiveChannel channel, {
  List<CopyGroup<LiveChannel>> groups = const [],
  EpgGuide? guide,
  void Function(LiveChannel channel)? onPlayed,
}) {
  final played = onPlayed;
  // The representative of each group: the picked copy for its own
  // group, the best copy for the rest.
  final representatives = <LiveChannel>[];
  for (final group in groups) {
    representatives.add(
      group.copies.any((copy) => copy.id == channel.id) ? channel : group.best,
    );
  }
  List<String> guideIdsOf(LiveChannel c) {
    for (final group in groups) {
      if (group.copies.any((copy) => copy.id == c.id)) {
        return [
          for (final copy in group.copies)
            if (copy.epgChannelId case final id? when id.isNotEmpty) id,
        ];
      }
    }
    return [if (c.epgChannelId case final id? when id.isNotEmpty) id];
  }

  PlaybackTarget build(LiveChannel c) => PlaybackTarget(
    kind: PlaybackKind.live,
    id: c.id,
    title: cleanTitle(c.title),
    subtitle: qualityOfTitle(c.title)?.label ?? 'Estándar',
    imageUrl: c.logoUrl,
    url: repo.liveUrl(c),
    channelListBuilder: representatives.length < 2
        ? null
        : () => [for (final other in representatives) build(other)],
    onChannelPlayed: played == null
        ? null
        : (target) {
            for (final other in representatives) {
              if (other.id == target.id) played(other);
            }
          },
    epgChannelIds: guideIdsOf(c),
    initialEpgGuide: guide,
    epgGuideLoader: repo.liveGuide,
    shortEpgLoader: () => repo.channelGuide(c),
  );
  return build(channel);
}

/// Target for a movie.
PlaybackTarget movieTarget(CatalogRepository repo, Movie movie) =>
    PlaybackTarget(
      kind: PlaybackKind.movie,
      id: movie.id,
      title: movie.title,
      subtitle: movie.year,
      imageUrl: movie.posterUrl,
      url: repo.movieUrl(movie),
    );

/// Target for [episode] of [detail], with its neighbours in playback order.
PlaybackTarget episodeTarget(
  CatalogRepository repo,
  SeriesDetail detail,
  Episode episode,
) {
  final ordered = [
    for (final season in detail.seasons) ...?detail.episodesBySeason[season],
  ];
  // Build neighbours on demand so every episode keeps the full queue. Without
  // this, skipping once would lose both skip buttons.
  PlaybackTarget buildAt(int i) => PlaybackTarget(
    kind: PlaybackKind.episode,
    id: ordered[i].id,
    title: detail.series.title,
    subtitle:
        'T${ordered[i].season} E${ordered[i].number} · ${ordered[i].title}',
    seriesId: detail.series.id,
    imageUrl: detail.series.coverUrl,
    url: repo.episodeUrl(ordered[i]),
    previousBuilder: i > 0 ? () => buildAt(i - 1) : null,
    upNextBuilder: () => [
      for (var j = i + 1; j < ordered.length; j++) buildAt(j),
    ],
  );

  final index = ordered.indexWhere((e) => e.id == episode.id);
  if (index < 0) {
    return PlaybackTarget(
      kind: PlaybackKind.episode,
      id: episode.id,
      title: detail.series.title,
      subtitle: 'T${episode.season} E${episode.number} · ${episode.title}',
      seriesId: detail.series.id,
      imageUrl: detail.series.coverUrl,
      url: repo.episodeUrl(episode),
    );
  }
  return buildAt(index);
}
