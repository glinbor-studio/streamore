import 'package:meta/meta.dart';
import 'package:streamora/features/catalog/domain/epg.dart';

// The queue parameters of PlaybackTarget keep their public names
// while private fields back the getters, so initializing formals
// cannot be used for them.
// ignore_for_file: prefer_initializing_formals

/// What kind of content is being played.
enum PlaybackKind {
  /// A live TV channel (no progress is stored).
  live,

  /// A movie.
  movie,

  /// An episode of a series.
  episode,
}

/// Everything the player needs to start an item.
///
/// Holds the playback URL, which may embed credentials: never log it and
/// never persist it.
@immutable
class PlaybackTarget {
  /// Creates a target.
  const new({
    required this.kind,
    required this.id,
    required this.title,
    required this.url,
    this.subtitle,
    this.seriesId,
    this.imageUrl,
    List<PlaybackTarget> upNext = const [],
    PlaybackTarget? previous,
    this.upNextBuilder,
    this.previousBuilder,
    this.channelListBuilder,
    this.onChannelPlayed,
    this.epgChannelIds = const [],
    this.initialEpgGuide,
    this.epgGuideLoader,
    this.shortEpgLoader,
    this.sourceGroupId,
    this.sourceCopiesBuilder,
    this.manualSource = false,
    this.rememberedSource = false,
    this.onSourceConfirmed,
    this.onSourceForgotten,
  }) : _upNext = upNext,
       _previous = previous;

  /// Kind of content.
  final PlaybackKind kind;

  /// Identifier inside its kind (stream or episode id).
  final int id;

  /// Title shown in the player.
  final String title;

  /// Playback URL.
  final String url;

  /// Secondary line, such as "S1 E3".
  final String? subtitle;

  /// Series the episode belongs to, for episodes.
  final int? seriesId;

  /// Cover of the movie or series, saved with a download of it.
  final String? imageUrl;

  /// Episodes that follow this one, in playback order.
  List<PlaybackTarget> get upNext =>
      _upNext.isEmpty ? (upNextBuilder?.call() ?? const []) : _upNext;

  final List<PlaybackTarget> _upNext;

  /// Episode that comes before this one, if any.
  PlaybackTarget? get previous => _previous ?? previousBuilder?.call();

  final PlaybackTarget? _previous;

  /// Builds the next episode on demand, keeping the whole queue linked.
  final List<PlaybackTarget> Function()? upNextBuilder;

  /// Builds the previous episode on demand, keeping the whole queue linked.
  final PlaybackTarget? Function()? previousBuilder;

  /// Builds the source channel list on demand, for live zapping; null
  /// when there is no other channel to zap to.
  ///
  /// The list the user entered from (filtered grid, favourites or
  /// recents), in visible order, this channel included.
  final List<PlaybackTarget> Function()? channelListBuilder;

  /// Source channels for zapping; empty outside live TV.
  ///
  /// Built once per target and remembered: it can be every channel of
  /// the provider. The cache lives in an [Expando] so the target
  /// itself stays immutable and const-constructible.
  List<PlaybackTarget> get channelList {
    final builder = channelListBuilder;
    if (builder == null) return const [];
    return _channelLists[this] ??= builder();
  }

  static final _channelLists = Expando<List<PlaybackTarget>>();

  /// Whether previous/next channel buttons make sense.
  ///
  /// Never builds [channelList]: the player asks this while building,
  /// on the main thread, for every copy or channel it switches to.
  bool get canZap => kind == PlaybackKind.live && channelListBuilder != null;

  /// Told when zapping or the channel panel starts this channel, so
  /// the catalog can mark it in recents.
  final void Function(PlaybackTarget target)? onChannelPlayed;

  /// Guide channel ids of every copy of this channel, best quality
  /// first; empty outside live TV. The guide is indexed by these.
  final List<String> epgChannelIds;

  /// Guide already downloaded before entering the player, when there
  /// is one, so the programme line paints without waiting.
  final EpgGuide? initialEpgGuide;

  /// Downloads the whole guide again, for the player refresh. Never
  /// blocks playback: the line appears when it arrives.
  final Future<EpgGuide> Function()? epgGuideLoader;

  /// This channel's short EPG (`get_short_epg`), the fallback when
  /// the XMLTV guide has no programme running for the channel.
  final Future<List<EpgProgramme>> Function()? shortEpgLoader;

  /// Id of the channel group this copy belongs to (the best copy's
  /// id); null outside live TV. Zapping recognises the group, so a
  /// failover copy still knows where it sits in the channel list.
  final int? sourceGroupId;

  /// Builds every copy of this channel in failover trial order on
  /// demand, this channel's starting copy first. Lazy like the
  /// channel list: building copies builds their playback URLs.
  final List<PlaybackTarget> Function()? sourceCopiesBuilder;

  /// Copies of this channel in trial order; just itself outside
  /// live TV or when the channel has a single copy. Built once per
  /// target, like [channelList].
  List<PlaybackTarget> get sourceCopies {
    final builder = sourceCopiesBuilder;
    if (builder == null) return [this];
    return _sourceCopies[this] ??= builder();
  }

  static final _sourceCopies = Expando<List<PlaybackTarget>>();

  /// Whether the user picked this copy by hand. A manual pick leads
  /// the trial order; the automatic walk still covers the rest.
  final bool manualSource;

  /// Whether this copy is the one remembered from an earlier stable
  /// playback of its group.
  final bool rememberedSource;

  /// Told when this copy played stably and should be remembered
  /// for its group.
  final void Function(PlaybackTarget target)? onSourceConfirmed;

  /// Told when this remembered copy failed and should be forgotten.
  final void Function(PlaybackTarget target)? onSourceForgotten;

  /// Key under which progress is stored; null for live TV.
  String? get progressKey =>
      kind == PlaybackKind.live ? null : '${kind.name}:$id';

  /// Key under which the watched marker is stored; null for live TV.
  String? get watchedKey =>
      kind == PlaybackKind.live ? null : '${kind.name}:$id';

  /// Copy with a different queue of following episodes.
  PlaybackTarget withUpNext(List<PlaybackTarget> next) => PlaybackTarget(
    kind: kind,
    id: id,
    title: title,
    url: url,
    subtitle: subtitle,
    seriesId: seriesId,
    imageUrl: imageUrl,
    previousBuilder: previousBuilder,
    previous: _previous,
    upNext: next,
    channelListBuilder: channelListBuilder,
    onChannelPlayed: onChannelPlayed,
    epgChannelIds: epgChannelIds,
    initialEpgGuide: initialEpgGuide,
    epgGuideLoader: epgGuideLoader,
    shortEpgLoader: shortEpgLoader,
    sourceGroupId: sourceGroupId,
    sourceCopiesBuilder: sourceCopiesBuilder,
    manualSource: manualSource,
    rememberedSource: rememberedSource,
    onSourceConfirmed: onSourceConfirmed,
    onSourceForgotten: onSourceForgotten,
  );

  /// Copy with explicit neighbours in the episode queue.
  PlaybackTarget withNeighbours({
    PlaybackTarget? previous,
    List<PlaybackTarget>? upNext,
  }) => PlaybackTarget(
    kind: kind,
    id: id,
    title: title,
    url: url,
    subtitle: subtitle,
    seriesId: seriesId,
    imageUrl: imageUrl,
    previous: previous ?? _previous,
    previousBuilder: previousBuilder,
    upNext: upNext ?? _upNext,
    upNextBuilder: upNextBuilder,
    channelListBuilder: channelListBuilder,
    onChannelPlayed: onChannelPlayed,
    epgChannelIds: epgChannelIds,
    initialEpgGuide: initialEpgGuide,
    epgGuideLoader: epgGuideLoader,
    shortEpgLoader: shortEpgLoader,
    sourceGroupId: sourceGroupId,
    sourceCopiesBuilder: sourceCopiesBuilder,
    manualSource: manualSource,
    rememberedSource: rememberedSource,
    onSourceConfirmed: onSourceConfirmed,
    onSourceForgotten: onSourceForgotten,
  );
}

/// Full playback queue for [target], in playback order.
///
/// media_kit only shows its skip buttons when its playlist has more than one
/// item, so episodes are handed over as a whole queue. Movies and live streams
/// stay as a single item.
List<PlaybackTarget> playbackQueue(PlaybackTarget target) {
  if (target.kind != PlaybackKind.episode) return [target];
  final before = <PlaybackTarget>[];
  final seen = <int>{target.id};
  var current = target.previous;
  while (current != null && seen.add(current.id)) {
    before.insert(0, current);
    current = current.previous;
  }
  return [...before, target, ...target.upNext];
}

/// Channel [delta] steps from [target] in its source list, wrapping
/// around both ends like a TV. Null when there is nowhere to zap to.
///
/// Zapping opens one stream at a time on purpose: handing mpv a
/// playlist of hundreds of channels could auto-advance when a stream
/// drops.
PlaybackTarget? zapTarget(PlaybackTarget target, int delta) {
  final channels = target.channelList;
  if (channels.length < 2) return null;
  // The playing copy may not be the list representative after a
  // source failover; the group id still places it in the list.
  final groupId = target.sourceGroupId;
  var index = groupId == null
      ? -1
      : channels.indexWhere((c) => c.sourceGroupId == groupId);
  if (index < 0) index = channels.indexWhere((c) => c.id == target.id);
  if (index < 0) return null;
  return channels[(index + delta) % channels.length];
}

/// Saved watching position of a movie or episode.
@immutable
class WatchProgress {
  /// Creates a progress entry.
  const new({
    required this.key,
    required this.kind,
    required this.id,
    required this.title,
    required this.positionMs,
    required this.durationMs,
    required this.updatedAtMs,
    this.subtitle,
    this.seriesId,
  });

  /// Restores an entry from [json].
  factory fromJson(Map<String, dynamic> json) => WatchProgress(
    key: json['key'] as String,
    kind: PlaybackKind.values.byName(json['kind'] as String),
    id: json['id'] as int,
    title: json['title'] as String,
    subtitle: json['subtitle'] as String?,
    seriesId: json['seriesId'] as int?,
    positionMs: json['positionMs'] as int,
    durationMs: json['durationMs'] as int,
    updatedAtMs: json['updatedAtMs'] as int,
  );

  /// Storage key, `kind:id`.
  final String key;

  /// Movie or episode.
  final PlaybackKind kind;

  /// Identifier inside its kind.
  final int id;

  /// Title at the time of saving.
  final String title;

  /// Secondary line, such as "S1 E3".
  final String? subtitle;

  /// Series id for episodes.
  final int? seriesId;

  /// Last position in milliseconds.
  final int positionMs;

  /// Total duration in milliseconds.
  final int durationMs;

  /// When it was saved, milliseconds since epoch.
  final int updatedAtMs;

  /// Fraction watched from 0 to 1.
  double get fraction =>
      durationMs <= 0 ? 0 : (positionMs / durationMs).clamp(0, 1);

  /// Serializes the entry. Never contains a URL.
  Map<String, dynamic> toJson() => {
    'key': key,
    'kind': kind.name,
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'seriesId': seriesId,
    'positionMs': positionMs,
    'durationMs': durationMs,
    'updatedAtMs': updatedAtMs,
  };
}
