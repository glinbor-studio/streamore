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
/// [onPlayed] hears about every channel zapping or a source
/// failover starts, so recents follow. Titles are the clean card
/// names, the quality rides in the subtitle and the logo in the
/// image, for the channel panel.
///
/// Every target also carries its group's copies in failover trial
/// order, built lazily: the starting copy first (the [manual] pick,
/// the remembered copy or the best one), then the remembered copy
/// after a manual pick, then the rest best quality first.
/// [rememberedCopyIds] maps group id (best copy id) to the copy
/// that last played stably; it is read when targets are built, so
/// confirming or forgetting during playback shows on the next zap.
/// [onSourceConfirmed] and [onSourceForgotten] hear about stable
/// and failed remembered copies, by group and copy id.
PlaybackTarget liveTarget(
  CatalogRepository repo,
  LiveChannel channel, {
  List<CopyGroup<LiveChannel>> groups = const [],
  EpgGuide? guide,
  void Function(LiveChannel channel)? onPlayed,
  bool manual = false,
  Map<int, int> rememberedCopyIds = const {},
  void Function(int groupId, int copyId)? onSourceConfirmed,
  void Function(int groupId, int copyId)? onSourceForgotten,
}) {
  final played = onPlayed;
  final effectiveGroups = groups.isEmpty
      ? [
          CopyGroup([channel]),
        ]
      : groups.any((g) => g.copies.any((c) => c.id == channel.id))
      ? groups
      : [
          CopyGroup([channel]),
          ...groups,
        ];

  // Indexed once: building the channel list builds one target per
  // group, and looking each group up by scanning every group made
  // that quadratic in the size of the provider. Entering from a
  // reminder the list is every channel, and the player asks for it
  // while building, so the scan saturated the main thread until
  // Android showed the not-responding dialog.
  final groupByCopyId = <int, CopyGroup<LiveChannel>>{
    for (final group in effectiveGroups)
      for (final copy in group.copies) copy.id: group,
  };
  final copyById = <int, LiveChannel>{
    for (final group in effectiveGroups)
      for (final copy in group.copies) copy.id: copy,
  };

  CopyGroup<LiveChannel> groupOf(LiveChannel c) =>
      groupByCopyId[c.id] ?? CopyGroup([c]);

  int groupIdOf(CopyGroup<LiveChannel> group) => group.best.id;

  LiveChannel? rememberedOf(CopyGroup<LiveChannel> group) {
    final rememberedId = rememberedCopyIds[groupIdOf(group)];
    for (final copy in group.copies) {
      if (copy.id == rememberedId) return copy;
    }
    return null;
  }

  /// Trial order for [group] starting at [anchor]: the anchor, the
  /// remembered copy next after a manual pick, then quality order.
  List<LiveChannel> trialOrder(
    CopyGroup<LiveChannel> group,
    LiveChannel anchor, {
    required bool manualAnchor,
  }) {
    final ordered = <LiveChannel>[anchor];
    if (manualAnchor) {
      final remembered = rememberedOf(group);
      if (remembered != null && remembered.id != anchor.id) {
        ordered.add(remembered);
      }
    }
    for (final copy in group.copies) {
      if (!ordered.any((c) => c.id == copy.id)) ordered.add(copy);
    }
    return ordered;
  }

  List<String> guideIdsOf(LiveChannel c) => [
    for (final copy in groupOf(c).copies)
      if (copy.epgChannelId case final id? when id.isNotEmpty) id,
  ];

  // Builds the target for copy [c] of the group anchored at
  // [anchor] (the copy playback of that group starts from). Every
  // copy of the group shares the anchor's trial order and channel
  // list, so failover and zapping agree wherever they start.
  PlaybackTarget build(
    LiveChannel c, {
    required LiveChannel anchor,
    required bool manualAnchor,
  }) {
    final group = groupOf(anchor);
    final groupId = groupIdOf(group);
    return PlaybackTarget(
      kind: PlaybackKind.live,
      id: c.id,
      title: cleanTitle(c.title),
      subtitle: qualityOfTitle(c.title)?.label ?? 'Estándar',
      imageUrl: c.logoUrl,
      url: repo.liveUrl(c),
      channelListBuilder: effectiveGroups.length < 2
          ? null
          : () => [
              for (final otherGroup in effectiveGroups)
                if (groupIdOf(otherGroup) == groupId)
                  build(anchor, anchor: anchor, manualAnchor: manualAnchor)
                else
                  build(
                    rememberedOf(otherGroup) ?? otherGroup.best,
                    anchor: rememberedOf(otherGroup) ?? otherGroup.best,
                    manualAnchor: false,
                  ),
            ],
      onChannelPlayed: played == null
          ? null
          : (target) {
              final copy = copyById[target.id];
              if (copy != null) played(copy);
            },
      epgChannelIds: guideIdsOf(c),
      initialEpgGuide: guide,
      epgGuideLoader: repo.liveGuide,
      shortEpgLoader: () => repo.channelGuide(c),
      sourceGroupId: groupId,
      sourceCopiesBuilder: () => [
        for (final copy in trialOrder(
          group,
          anchor,
          manualAnchor: manualAnchor,
        ))
          build(copy, anchor: anchor, manualAnchor: manualAnchor),
      ],
      manualSource: manualAnchor && c.id == anchor.id,
      rememberedSource: rememberedCopyIds[groupId] == c.id,
      onSourceConfirmed: onSourceConfirmed == null
          ? null
          : (target) => onSourceConfirmed(groupId, target.id),
      onSourceForgotten: onSourceForgotten == null
          ? null
          : (target) => onSourceForgotten(groupId, target.id),
    );
  }

  return build(channel, anchor: channel, manualAnchor: manual);
}

/// Target for a movie.
PlaybackTarget movieTarget(CatalogRepository repo, Movie movie) =>
    PlaybackTarget(
      kind: PlaybackKind.movie,
      id: movie.id,
      title: cleanTitle(movie.title),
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
    title: cleanTitle(detail.series.title),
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
      title: cleanTitle(detail.series.title),
      subtitle: 'T${episode.season} E${episode.number} · ${episode.title}',
      seriesId: detail.series.id,
      imageUrl: detail.series.coverUrl,
      url: repo.episodeUrl(episode),
    );
  }
  return buildAt(index);
}
