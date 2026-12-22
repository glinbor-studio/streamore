import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:streamora/app/watched.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/player/domain/media_sources.dart';
import 'package:streamora/features/player/domain/picture_in_picture.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/domain/playback_error.dart';
import 'package:streamora/features/player/domain/playback_recovery.dart';
import 'package:streamora/features/player/domain/progress_repository.dart';
import 'package:streamora/features/player/domain/resume_policy.dart';
import 'package:streamora/features/player/domain/seek.dart';
import 'package:streamora/features/player/domain/video_fit.dart';
import 'package:streamora/features/player/domain/watched_repository.dart';
import 'package:streamora/features/player/presentation/channel_list_panel.dart';
import 'package:streamora/features/player/presentation/desktop_shortcuts.dart';
import 'package:streamora/features/player/presentation/desktop_video_controls.dart';
import 'package:streamora/features/player/presentation/epg_guide_panel.dart';
import 'package:streamora/features/player/presentation/episode_label.dart';
import 'package:streamora/features/player/presentation/live_badge.dart';
import 'package:streamora/features/player/presentation/mobile_player_controls.dart';
import 'package:streamora/features/player/presentation/picture_in_picture.dart';
import 'package:streamora/features/player/presentation/playback_error_banner.dart';
import 'package:streamora/features/player/presentation/player_navigation.dart';
import 'package:streamora/features/player/presentation/player_orientation.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/features/player/presentation/track_choices.dart';
import 'package:streamora/features/player/presentation/track_picker_sheet.dart';
import 'package:streamora/shared/user_agent_client.dart';
import 'package:volume_controller/volume_controller.dart';

/// Full-screen video player for live TV, movies and episodes.
class PlayerScreen extends ConsumerStatefulWidget {
  /// Creates the player for [target].
  const new({required this.target, super.key});

  /// What to play.
  final PlaybackTarget target;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen>
    with WidgetsBindingObserver {
  static const bool _androidEmulatorFallback = bool.fromEnvironment(
    'STREAMORA_ANDROID_EMULATOR',
  );

  late final Player _player = Player(
    configuration: const PlayerConfiguration(
      // Xtream playback only needs http(s); drop file, udp, rtp and data.
      protocolWhitelist: ['tcp', 'tls', 'http', 'https', 'crypto'],
    ),
  );
  late final VideoController _controller = VideoController(
    _player,
    configuration: _androidEmulatorFallback && Platform.isAndroid
        ? const VideoControllerConfiguration(
            // Workaround for Android emulator EGL/GLES black video with vo=gpu.
            // See media-kit/media-kit#1343.
            vo: 'mediacodec_embed',
            hwdec: 'mediacodec',
          )
        : const VideoControllerConfiguration(),
  );
  late final ProgressRepository _repo = ref.read(progressRepositoryProvider);
  late final WatchedRepository _watched = ref.read(watchedRepositoryProvider);
  late final ProviderContainer _container = ProviderScope.containerOf(context);
  late PlaybackTarget _target = widget.target;
  // The download button follows the episode that is playing.
  late final ValueNotifier<PlaybackTarget> _current = ValueNotifier(
    widget.target,
  );
  List<PlaybackTarget> _queue = const [];
  int _queueIndex = 0;
  final List<StreamSubscription<Object?>> _subs = [];
  Timer? _saveTimer;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _failed = false;
  String _errorMessage = genericPlaybackError;
  Duration _failedAt = Duration.zero;
  final PlaybackRecovery _recovery = PlaybackRecovery();
  // Picture-in-picture (Android): armed while playing so leaving the
  // app floats the video; _inPip hides the controls in the window.
  static const PictureInPictureChannel _pip = PictureInPictureChannel();
  bool _playing = false;
  bool _inPip = false;
  bool _allowPop = false;
  int? _videoWidth;
  int? _videoHeight;
  // Levels the gestures start from; the mobile controls wait for them.
  ({double volume, double brightness})? _gestureStart;

  // media_kit_video does not rebuild its controls when the theme changes, so
  // the episode texts live in a notifier that the controls listen to.
  late final ValueNotifier<EpisodeLabels> _labels = ValueNotifier(
    EpisodeLabels.of(widget.target),
  );

  // The audio/subtitle buttons only show when the media offers a
  // choice of tracks; hidden until mpv reports them.
  final ValueNotifier<TrackChoices> _trackChoices = ValueNotifier((
    audio: false,
    subtitles: false,
  ));

  // Programme guide of the watched channel. Playback never waits for
  // it: the line next to EN DIRECTO appears when the guide arrives
  // and stays away when it fails.
  EpgGuide _epgGuide = EpgGuide.empty;
  bool _epgGuideSettled = false;
  List<EpgProgramme> _epgSchedule = const [];
  final Map<int, ({List<EpgProgramme> programmes, DateTime fetchedAt})>
  _shortEpg = {};
  final Set<int> _shortEpgLoading = {};
  Timer? _epgTick;
  Timer? _epgRefresh;
  Timer? _epgRetry;
  final ValueNotifier<LiveGuideState?> _liveGuide = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_pipAvailable) {
      _pip.setHandlers(
        onModeChanged: (inPip) {
          if (mounted) setState(() => _inPip = inPip);
        },
        // The buttons in the floating window.
        onPlayPause: () => unawaited(_player.playOrPause()),
        onPrevious: _previous,
        onNext: _next,
      );
    }
    unawaited(PlayerOrientation.enter());
    if (!_isDesktop) unawaited(_loadGestureStart());
    _subs
      ..add(
        _player.stream.position.listen((p) {
          _position = p;
          _recovery.onPosition(p);
          // Playback moving on means the error was not fatal: drop the banner.
          if (_failed &&
              mounted &&
              p >= _failedAt + const Duration(seconds: 1)) {
            setState(() => _failed = false);
          }
        }),
      )
      ..add(_player.stream.duration.listen((d) => _duration = d))
      ..add(
        _player.stream.tracks.listen((tracks) {
          _trackChoices.value = trackChoices(
            audioTracks: tracks.audio
                .where((t) => t != AudioTrack.auto() && t != AudioTrack.no())
                .length,
            subtitleTracks: tracks.subtitle
                .where(
                  (t) => t != SubtitleTrack.auto() && t != SubtitleTrack.no(),
                )
                .length,
          );
        }),
      )
      ..add(
        _player.stream.playing.listen((playing) {
          if (_playing == playing) return;
          _playing = playing;
          // Rebuild so the system back button floats a playing video
          // and leaves the player when paused.
          if (mounted) setState(() {});
          _syncPip();
        }),
      )
      ..add(
        _player.stream.width.listen((w) {
          _videoWidth = w;
          _syncPip();
        }),
      )
      ..add(
        _player.stream.height.listen((h) {
          _videoHeight = h;
          _syncPip();
        }),
      )
      ..add(
        _player.stream.error.listen((message) {
          if (!mounted) return;
          _errorMessage = describePlaybackError(message);
          // Streams drop while the app is in the background: reopen at the
          // current position before showing the error.
          final at = _position;
          if (_recovery.tryRecover(at)) {
            unawaited(
              Future<void>.delayed(_recovery.retryDelay, () {
                if (mounted && !_failed) unawaited(_open(resumeAt: at));
              }),
            );
          } else {
            setState(() {
              _failed = true;
              _failedAt = at;
            });
          }
        }),
      )
      ..add(
        _player.stream.completed.listen((done) {
          if (done) unawaited(_save());
        }),
      )
      ..add(
        _player.stream.playlist.listen((playlist) {
          final i = playlist.index;
          if (!mounted || i < 0 || i >= _queue.length || i == _queueIndex) {
            return;
          }
          // Save the outgoing episode before switching target: media_kit may
          // advance on its own when a playlist item finishes.
          unawaited(_save());
          _trackChoices.value = (audio: false, subtitles: false);
          setState(() {
            _queueIndex = i;
            _target = _queue[i];
            _position = Duration.zero;
            _duration = Duration.zero;
          });
          _refreshLabels();
          _syncPip();
        }),
      );
    _saveTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(_save()),
    );
    if (_isLive) {
      // The guide downloaded in Live paints the line at once; without
      // it, one download runs alongside playback, never before it.
      _epgGuide = widget.target.initialEpgGuide ?? EpgGuide.empty;
      _epgGuideSettled = !_epgGuide.isEmpty;
      _refreshEpg();
      if (!_epgGuideSettled) unawaited(_loadEpgGuide());
      // Progress repaints every minute; the guide refreshes every 45,
      // like the channel cards.
      _epgTick = Timer.periodic(
        const Duration(minutes: 1),
        (_) => _refreshEpg(),
      );
      _epgRefresh = Timer.periodic(
        const Duration(minutes: 45),
        (_) => unawaited(_loadEpgGuide()),
      );
    }
    unawaited(_open());
  }

  Future<void> _open({Duration? resumeAt}) async {
    final queue = playbackQueue(_target);
    final index = queue.indexWhere(
      (item) => item.kind == _target.kind && item.id == _target.id,
    );
    final queueIndex = index < 0 ? 0 : index;
    if (mounted) setState(() => _failed = false);

    final key = _target.progressKey;
    final saved = key == null ? null : await _repo.get(key);
    final start = resumeAt ?? ResumePolicy.resumeAt(saved);
    _queue = queue;
    _queueIndex = queueIndex;
    _refreshLabels();
    try {
      final sources = await mediaSources(
        queue,
        ref.read(localFileLookupProvider),
      );
      if (!mounted) return;
      await _player.open(
        Playlist([
          for (var i = 0; i < queue.length; i++)
            Media(
              sources[i],
              httpHeaders: {'User-Agent': xtreamUserAgent},
              start:
                  queue[i].kind == _target.kind &&
                      queue[i].id == _target.id &&
                      start != Duration.zero
                  ? start
                  : null,
            ),
        ], index: queueIndex),
      );
    } on Object {
      if (mounted) {
        setState(() {
          _failed = true;
          _failedAt = _position;
          _errorMessage = genericPlaybackError;
        });
      }
    }
  }

  Future<void> _loadGestureStart() async {
    // The system volume UI would cover the gesture indicator.
    VolumeController.instance.showSystemUI = false;
    final volume = await _readLevel(VolumeController.instance.getVolume(), 0.5);
    final brightness = await _readLevel(
      ScreenBrightness.instance.application,
      1,
    );
    if (mounted) {
      setState(() => _gestureStart = (volume: volume, brightness: brightness));
    }
  }

  Future<double> _readLevel(Future<double> read, double fallback) async {
    try {
      return (await read.timeout(const Duration(seconds: 1))).clamp(0.0, 1.0);
    } on Object {
      // Gestures are a convenience: start from a sensible level instead.
      return fallback;
    }
  }

  Future<void> _setVolume(double value) async {
    try {
      await VolumeController.instance.setVolume(value);
    } on Object {
      // Best effort: a failed change must not interrupt playback.
    }
  }

  Future<void> _setBrightness(double value) async {
    try {
      await ScreenBrightness.instance.setApplicationScreenBrightness(value);
    } on Object {
      // Best effort: a failed change must not interrupt playback.
    }
  }

  Future<void> _restoreGestureTargets() async {
    VolumeController.instance.showSystemUI = true;
    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
    } on Object {
      // Nothing to restore when the brightness was never changed.
    }
  }

  void _refreshLabels() {
    _current.value = _target;
    _labels.value = EpisodeLabels.of(
      _target,
      previous: _queueIndex > 0 ? _queue[_queueIndex - 1] : null,
      next: _queueIndex < _queue.length - 1 ? _queue[_queueIndex + 1] : null,
    );
  }

  Future<void> _markWatched() async {
    final key = _target.watchedKey;
    if (key == null) return;
    await _watched.setWatched(key, true);
    _container.invalidate(watchedKeysProvider);
  }

  Future<void> _save() async {
    final key = _target.progressKey;
    if (key == null) return;
    if (!ResumePolicy.shouldTrack(_position, _duration)) return;
    if (ResumePolicy.isFinished(_position, _duration)) {
      await _repo.remove(key);
      await _markWatched();
    } else {
      await _repo.save(
        WatchProgress(
          key: key,
          kind: _target.kind,
          id: _target.id,
          title: _target.title,
          subtitle: _target.subtitle,
          seriesId: _target.seriesId,
          positionMs: _position.inMilliseconds,
          durationMs: _duration.inMilliseconds,
          updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
    _container.invalidate(continueWatchingProvider);
  }

  Future<void> _seekBy(Duration delta) =>
      _player.seek(seekBy(_position, delta, _duration));

  /// Previous episode, or previous channel when zapping.
  void _previous() {
    if (_target.canZap) {
      _zap(-1);
    } else {
      unawaited(_player.previous());
    }
  }

  /// Next episode, or next channel when zapping.
  void _next() {
    if (_target.canZap) {
      _zap(1);
    } else {
      unawaited(_player.next());
    }
  }

  /// Zaps [delta] channels through the source list, wrapping around.
  void _zap(int delta) {
    final next = zapTarget(_target, delta);
    if (next != null) _switchChannel(next);
  }

  /// Starts [channel] without leaving the player; recents follow.
  void _switchChannel(PlaybackTarget channel) {
    if (channel.id == _target.id) return;
    _recovery.reset();
    _trackChoices.value = (audio: false, subtitles: false);
    setState(() {
      _target = channel;
      _position = Duration.zero;
      _duration = Duration.zero;
      _failed = false;
    });
    _refreshLabels();
    _refreshEpg();
    _syncPip();
    channel.onChannelPlayed?.call(channel);
    unawaited(_open());
  }

  Future<void> _showChannels() {
    final now = DateTime.now();
    final channels = _target.channelList;
    return showChannelList(
      context,
      channels: channels,
      currentId: _target.id,
      onPick: _switchChannel,
      programmes: {
        for (final channel in channels)
          channel.id: ?_currentProgrammeOf(channel, now),
      },
    );
  }

  /// Programme running on [channel] from the guide in memory; the
  /// watched channel may also come from its short EPG fallback.
  EpgProgramme? _currentProgrammeOf(PlaybackTarget channel, DateTime now) {
    final fromGuide = _epgGuide.currentFor(channel.epgChannelIds, now);
    if (fromGuide != null || channel.id != _target.id) return fromGuide;
    final first = _epgSchedule.firstOrNull;
    return first != null && first.isOnAt(now) ? first : null;
  }

  Future<void> _showGuide() {
    _refreshEpg();
    return showEpgGuide(
      context,
      channelTitle: _target.title,
      schedule: _epgSchedule,
      now: DateTime.now(),
    );
  }

  /// Downloads the whole guide without touching playback. A failure
  /// keeps whatever guide is on screen and retries in five minutes;
  /// the short EPG fallback covers the watched channel meanwhile.
  Future<void> _loadEpgGuide() async {
    final loader = _target.epgGuideLoader;
    if (loader == null) {
      _epgGuideSettled = true;
      _refreshEpg();
      return;
    }
    try {
      final guide = await loader();
      if (!mounted) return;
      if (!guide.isEmpty || !_epgGuideSettled) _epgGuide = guide;
      _epgGuideSettled = true;
    } on Object {
      if (!mounted) return;
      _epgGuideSettled = true;
      _epgRetry?.cancel();
      _epgRetry = Timer(
        const Duration(minutes: 5),
        () => unawaited(_loadEpgGuide()),
      );
    }
    _refreshEpg();
  }

  /// Repaints the programme line and the panel schedule for the
  /// watched channel from the guide in memory, zapping included, and
  /// asks for the short EPG when the XMLTV guide does not match.
  void _refreshEpg() {
    if (!_isLive || !mounted) return;
    final now = DateTime.now();
    _epgSchedule = resolveEpgSchedule(
      guide: _epgGuide,
      epgChannelIds: _target.epgChannelIds,
      shortEpg: _shortEpg[_target.id]?.programmes ?? const [],
      now: now,
    );
    final first = _epgSchedule.firstOrNull;
    _liveGuide.value = first != null && first.isOnAt(now)
        ? (current: first, now: now)
        : null;
    if (_liveGuide.value == null && _epgGuideSettled) {
      _maybeLoadShortEpg(now);
    }
  }

  /// `get_short_epg` for the watched channel only, once per channel
  /// until it runs out; a failure retries after five minutes.
  void _maybeLoadShortEpg(DateTime now) {
    final target = _target;
    final loader = target.shortEpgLoader;
    if (loader == null || _shortEpgLoading.contains(target.id)) return;
    final cached = _shortEpg[target.id];
    if (cached != null) {
      final upcoming = upcomingSchedule(cached.programmes, now);
      // Upcoming programmes already cover the next start; an empty or
      // exhausted answer is retried, but not every minute.
      if (upcoming.isNotEmpty ||
          now.difference(cached.fetchedAt) < const Duration(minutes: 5)) {
        return;
      }
    }
    _shortEpgLoading.add(target.id);
    unawaited(() async {
      try {
        final programmes = await loader();
        _shortEpg[target.id] = (
          programmes: programmes,
          fetchedAt: DateTime.now(),
        );
      } on Object {
        _shortEpg[target.id] = (
          programmes: const [],
          fetchedAt: DateTime.now(),
        );
      } finally {
        _shortEpgLoading.remove(target.id);
      }
      // Zapping may have moved on while this was in flight; the
      // answer stays cached for when the user zaps back.
      if (mounted && _target.id == target.id) _refreshEpg();
    }());
  }

  Future<void> _toggleVideoFit() async {
    final repo = ref.read(videoFitRepositoryProvider);
    final current = ref.read(videoFitProvider).value ?? VideoFitMode.fill;
    await repo.save(
      current == VideoFitMode.fill ? VideoFitMode.fit : VideoFitMode.fill,
    );
    if (mounted) ref.invalidate(videoFitProvider);
  }

  /// Track really playing for the mpv [property] (`aid` or `sid`).
  Future<String?> _activeTrack(String property, String current) async {
    String? resolved;
    final platform = _player.platform;
    if (current == 'auto' && platform is NativePlayer) {
      try {
        resolved = await platform.getProperty(property);
      } on Object {
        // Without the mpv answer no row is highlighted.
      }
    }
    return activeTrackId(current: current, resolved: resolved);
  }

  Future<void> _showAudioTracks() async {
    final tracks = _player.state.tracks.audio
        .where((t) => t != AudioTrack.auto() && t != AudioTrack.no())
        .toList();
    final selected = await _activeTrack('aid', _player.state.track.audio.id);
    final labels = trackLabels(
      [for (final t in tracks) (title: t.title, language: t.language)],
      fallback: 'Pista de audio',
      details: [
        for (final t in tracks)
          audioDetail(codec: t.codec, channels: t.channelscount),
      ],
    );
    if (!mounted) return;
    await showTrackPicker(
      context,
      title: 'Audio',
      emptyMessage: 'No hay pistas de audio disponibles',
      options: [
        for (final (i, t) in tracks.indexed)
          TrackPickerOption(
            label: labels[i],
            selected: t.id == selected,
            onSelected: () => _player.setAudioTrack(t),
          ),
      ],
    );
  }

  Future<void> _showSubtitleTracks() async {
    final tracks = _player.state.tracks.subtitle
        .where((t) => t != SubtitleTrack.auto() && t != SubtitleTrack.no())
        .toList();
    final selected = await _activeTrack('sid', _player.state.track.subtitle.id);
    final labels = trackLabels(
      [for (final t in tracks) (title: t.title, language: t.language)],
      fallback: 'Subtítulo',
      details: [for (final t in tracks) subtitleCodecName(t.codec)],
    );
    if (!mounted) return;
    await showTrackPicker(
      context,
      title: 'Subtítulos',
      options: [
        TrackPickerOption(
          label: 'Desactivados',
          selected: selected == 'no',
          onSelected: () => _player.setSubtitleTrack(SubtitleTrack.no()),
        ),
        for (final (i, t) in tracks.indexed)
          TrackPickerOption(
            label: labels[i],
            selected: t.id == selected,
            onSelected: () => _player.setSubtitleTrack(t),
          ),
      ],
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The stream usually died while the app was away: try again right away
    // instead of leaving the error screen up.
    if (state == AppLifecycleState.resumed && _failed) {
      _recovery.reset();
      unawaited(_open(resumeAt: _position));
    }
  }

  @override
  void dispose() {
    if (_pipAvailable) {
      _pip.setHandlers();
      unawaited(_pip.setAutoEnter(enabled: false, aspectRatio: _pipAspect));
    }
    WidgetsBinding.instance.removeObserver(this);
    _saveTimer?.cancel();
    _epgTick?.cancel();
    _epgRefresh?.cancel();
    _epgRetry?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    unawaited(_save());
    unawaited(_player.dispose());
    unawaited(PlayerOrientation.exit());
    _labels.dispose();
    _current.dispose();
    _trackChoices.dispose();
    _liveGuide.dispose();
    if (!_isDesktop) unawaited(_restoreGestureTargets());
    super.dispose();
  }

  /// Android is the only platform with a system floating window;
  /// Windows keeps its window and full-screen controls.
  bool get _pipAvailable => !_isDesktop && Platform.isAndroid;

  double get _pipAspect =>
      pipAspectRatio(width: _videoWidth, height: _videoHeight);

  void _syncPip() {
    if (!_pipAvailable) return;
    unawaited(
      _pip.setAutoEnter(enabled: _playing && !_failed, aspectRatio: _pipAspect),
    );
    // The pause/play button follows the playback state; series also
    // get previous/next episode buttons, like YouTube.
    unawaited(
      _pip.setPlaying(
        playing: _playing,
        aspectRatio: _pipAspect,
        hasPrevious: _hasPreviousEpisode,
        hasNext: _hasNextEpisode,
      ),
    );
  }

  Future<void> _enterPip() async {
    final entered = await _pip.enter(
      aspectRatio: _pipAspect,
      playing: _playing,
      hasPrevious: _hasPreviousEpisode,
      hasNext: _hasNextEpisode,
    );
    if (!entered && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'La ventana flotante no está disponible en este dispositivo',
          ),
        ),
      );
    }
  }

  /// Deliberate exit (back arrow, error banner): bypasses the
  /// back-to-PiP guard below.
  void _exitPlayer() {
    if (!_allowPop) setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) popPlayer(context);
    });
  }

  bool get _isLive => _target.kind == PlaybackKind.live;

  // PiP buttons: episodes at their ends, channels always (wrap).
  bool get _hasPreviousEpisode =>
      _target.canZap ||
      (_target.kind == PlaybackKind.episode && _queueIndex > 0);

  bool get _hasNextEpisode =>
      _target.canZap ||
      (_target.kind == PlaybackKind.episode && _queueIndex < _queue.length - 1);

  /// Windows uses mouse and keyboard instead of touch gestures.
  bool get _isDesktop => defaultTargetPlatform == TargetPlatform.windows;

  Widget _desktopControls(VideoState state) {
    final isLive = _isLive;
    final player = _player;

    final actions = DesktopShortcutActions(
      play: () => unawaited(player.play()),
      pause: () => unawaited(player.pause()),
      playOrPause: () => unawaited(player.playOrPause()),
      // Live streams have no seekable timeline; the seek bar is hidden too.
      seek: isLive ? (_) {} : (delta) => unawaited(_seekBy(delta)),
      volume: (delta) => unawaited(
        player.setVolume((player.state.volume + delta).clamp(0.0, 100.0)),
      ),
      toggleFullscreen: () => unawaited(state.toggleFullscreen()),
      exitFullscreen: () => unawaited(state.exitFullscreen()),
      isFullscreen: state.isFullscreen,
      close: () => popPlayer(context),
      // media_kit no-ops at the ends of the playlist; live zaps wrap.
      previousEpisode: _previous,
      nextEpisode: _next,
    );

    return desktopVideoControls(
      state: state,
      theme: desktopControlsTheme(
        actions: actions,
        isLive: isLive,
        labels: _labels,
        onBack: () => popPlayer(context),
        onSubtitles: () => unawaited(_showSubtitleTracks()),
        onAudio: () => unawaited(_showAudioTracks()),
        onToggleFit: () => unawaited(_toggleVideoFit()),
        download: _downloadSlot(),
        choices: _trackChoices,
        onPreviousChannel: _target.canZap ? () => _zap(-1) : null,
        onNextChannel: _target.canZap ? () => _zap(1) : null,
        onChannels: _target.canZap ? () => unawaited(_showChannels()) : null,
        guide: _isLive ? _liveGuide : null,
        onGuide: _isLive ? () => unawaited(_showGuide()) : null,
      ),
    );
  }

  /// Download button for movies and episodes; null for live TV or when the
  /// app gave none.
  Widget? _downloadSlot() {
    final build = ref.read(downloadButtonBuilderProvider);
    if (build == null || widget.target.kind == PlaybackKind.live) return null;
    return ValueListenableBuilder<PlaybackTarget>(
      valueListenable: _current,
      builder: (_, target, _) => build(target),
    );
  }

  @override
  Widget build(BuildContext context) {
    final videoFit = ref.watch(videoFitProvider).value ?? VideoFitMode.fill;
    final fit = switch (videoFit) {
      VideoFitMode.fill => BoxFit.cover,
      VideoFitMode.fit => BoxFit.contain,
    };

    final backAction = playerBackAction(
      isAndroid: _pipAvailable,
      isPlaying: _playing && !_inPip,
    );
    return PopScope(
      canPop: _allowPop || backAction == PlayerBackAction.exit,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // System back while playing floats the video; if the device
        // cannot, fall back to leaving the player.
        unawaited(
          _pip.enter(aspectRatio: _pipAspect, playing: _playing).then((
            entered,
          ) {
            if (!entered && mounted) _exitPlayer();
          }),
        );
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (_inPip)
              // Inside the floating window: just the video, no controls.
              Video(controller: _controller, fit: fit, controls: null)
            else if (_isDesktop)
              Video(
                controller: _controller,
                fit: fit,
                controls: _desktopControls,
              )
            else if (_gestureStart case final start?)
              MobilePlayerControls(
                labels: _labels,
                isLive: _isLive,
                canZap: _target.canZap,
                choices: _trackChoices,
                onBack: _exitPlayer,
                onChannels: () => unawaited(_showChannels()),
                guide: _isLive ? _liveGuide : null,
                onGuide: _isLive ? () => unawaited(_showGuide()) : null,
                onPreviousChannel: () => _zap(-1),
                onNextChannel: () => _zap(1),
                onSubtitles: () => unawaited(_showSubtitleTracks()),
                onAudio: () => unawaited(_showAudioTracks()),
                onToggleFit: () => unawaited(_toggleVideoFit()),
                download: _downloadSlot(),
                initialVolume: start.volume,
                initialBrightness: start.brightness,
                onVolumeChanged: (value) => unawaited(_setVolume(value)),
                onBrightnessChanged: (value) =>
                    unawaited(_setBrightness(value)),
                onPictureInPicture: _pipAvailable
                    ? () => unawaited(_enterPip())
                    : null,
                child: Video(controller: _controller, fit: fit),
              ),
            if (_failed)
              PlaybackErrorBanner(
                message: _errorMessage,
                onRetry: () => unawaited(
                  _open(resumeAt: _position > Duration.zero ? _position : null),
                ),
                onBack: _exitPlayer,
              ),
          ],
        ),
      ),
    );
  }
}
