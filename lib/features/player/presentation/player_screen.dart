import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:streamora/app/watched.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/player/domain/item_switch_guard.dart';
import 'package:streamora/features/player/domain/media_sources.dart';
import 'package:streamora/features/player/domain/picture_in_picture.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/domain/playback_error.dart';
import 'package:streamora/features/player/domain/playback_recovery.dart';
import 'package:streamora/features/player/domain/progress_repository.dart';
import 'package:streamora/features/player/domain/resume_policy.dart';
import 'package:streamora/features/player/domain/seek.dart';
import 'package:streamora/features/player/domain/source_failover.dart';
import 'package:streamora/features/player/domain/video_fit.dart';
import 'package:streamora/features/player/domain/watched_repository.dart';
import 'package:streamora/features/player/presentation/channel_list_panel.dart';
import 'package:streamora/features/player/presentation/desktop_shortcuts.dart';
import 'package:streamora/features/player/presentation/desktop_video_controls.dart';
import 'package:streamora/features/player/presentation/epg_guide_panel.dart';
import 'package:streamora/features/player/presentation/episode_label.dart';
import 'package:streamora/features/player/presentation/live_badge.dart';
import 'package:streamora/features/player/presentation/media_controls.dart';
import 'package:streamora/features/player/presentation/mobile_player_controls.dart';
import 'package:streamora/features/player/presentation/picture_in_picture.dart';
import 'package:streamora/features/player/presentation/playback_error_banner.dart';
import 'package:streamora/features/player/presentation/playback_start.dart';
import 'package:streamora/features/player/presentation/player_navigation.dart';
import 'package:streamora/features/player/presentation/player_orientation.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/features/player/presentation/player_spinner.dart';
import 'package:streamora/features/player/presentation/remote_shortcuts.dart';
import 'package:streamora/features/player/presentation/source_failover_notice.dart';
import 'package:streamora/features/player/presentation/track_choices.dart';
import 'package:streamora/features/player/presentation/track_picker_sheet.dart';
import 'package:streamora/shared/user_agent_client.dart';
import 'package:streamora/shared/widgets/action_sheet.dart';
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

  /// Keeps the end of the previous episode from being saved as the
  /// progress of the next one.
  final ItemSwitchGuard _switchGuard = ItemSwitchGuard();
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
  // Live source failover: walks the copies of the channel when the
  // playing one fails. _sourceCopies is the trial order of the
  // current channel; the policy decides, this screen acts.
  final SourceFailover _failover = SourceFailover();
  List<PlaybackTarget> _sourceCopies = const [];
  Timer? _failoverTimer;
  Timer? _noticeTimer;
  bool _showNotice = false;
  String? _noticeQuality;
  PlaybackErrorKind? _pendingErrorKind;
  int _openGeneration = 0;
  // Picture-in-picture (Android): armed while playing so leaving the
  // app floats the video; _inPip hides the controls in the window.
  static const PictureInPictureChannel _pip = PictureInPictureChannel();
  // Media keys and panel of Windows.
  static const MediaControlsChannel _mediaControls = MediaControlsChannel();
  bool _playing = false;
  bool _inPip = false;

  /// Television: back leaves instead of floating, no PiP button.
  bool _isTelevision = false;

  /// Brief pill confirming a remote action over the video.
  String? _remoteNotice;
  Timer? _remoteNoticeTimer;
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

  // Black until the first picture, buffering or not: a spinner covers
  // that wait from the moment the screen opens.
  final ValueNotifier<bool> _starting = ValueNotifier(true);
  final ValueNotifier<bool> _buffering = ValueNotifier(false);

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
          // Playback carries on in the floating window: lift any
          // background suspension. The notice stays hidden there.
          if (inPip) _failover.resume();
        },
        // The buttons in the floating window.
        onPlayPause: () => unawaited(_player.playOrPause()),
        onPrevious: _previous,
        onNext: _next,
        // The media session (remote, lock screen, Bluetooth).
        onPlay: () => unawaited(_player.play()),
        onPause: () => unawaited(_player.pause()),
        onStop: () => unawaited(_player.pause()),
        onSeek: (position) => unawaited(_player.seek(position)),
      );
      unawaited(_loadTelevision());
    }
    if (_isDesktop) {
      _mediaControls.listen(
        onPlay: () => unawaited(_player.play()),
        onPause: () => unawaited(_player.pause()),
        onPrevious: _previous,
        onNext: _next,
      );
    }
    if (widget.target.kind == PlaybackKind.live) {
      _startFailover(widget.target);
      _failoverTimer = Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => _tickFailover(),
      );
    }
    unawaited(PlayerOrientation.enter());
    if (!_isDesktop) unawaited(_loadGestureStart());
    _subs
      ..add(
        _player.stream.position.listen((p) {
          _position = p;
          _recovery.onPosition(p);
          if (_isLive) _handleFailover(_failover.onPosition(p));
          // Playback moving on means the error was not fatal: drop the banner.
          if (_failed &&
              mounted &&
              p >= _failedAt + const Duration(seconds: 1)) {
            setState(() => _failed = false);
            // The stream recovered after the search gave up: watch
            // this copy again from a fresh budget.
            if (_isLive) {
              _startFailover(_target);
              _failover.beginAttempt(_target.id);
            }
          }
        }),
      )
      ..add(_player.stream.duration.listen((d) => _duration = d))
      ..add(
        _player.stream.buffer.listen((b) {
          if (_isLive) _failover.onBuffer(b);
        }),
      )
      ..add(
        _player.stream.bufferingPercentage.listen((percent) {
          if (_isLive) _failover.onBufferPercentage(percent);
        }),
      )
      ..add(
        _player.stream.buffering.listen((buffering) {
          _buffering.value = buffering;
          if (_isLive) _failover.onBuffering(buffering);
        }),
      )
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
          if (_isLive) {
            // Pause suspends the failover timers; resuming grants
            // grace and then acts on an error that arrived paused.
            _failover.onPlaying(playing);
            if (playing) _flushPendingError();
          }
          // Rebuild so the system back button floats a playing video
          // and leaves the player when paused.
          if (mounted) setState(() {});
          _syncSystemControls();
        }),
      )
      ..add(
        _player.stream.width.listen((w) {
          _videoWidth = w;
          _syncSystemControls();
        }),
      )
      ..add(
        _player.stream.height.listen((h) {
          _videoHeight = h;
          _syncSystemControls();
        }),
      )
      ..add(
        _player.stream.error.listen((message) {
          if (!mounted) return;
          _errorMessage = describePlaybackError(message);
          if (_isLive && _sourceCopies.isNotEmpty) {
            // The failover policy retries or walks to the next copy;
            // an error while paused or backgrounded waits for resume.
            final kind = classifyPlaybackError(message);
            if (_failover.isSuspended) {
              _pendingErrorKind = kind;
            } else if (!_failed) {
              _handleFailover(_failover.onError(kind));
            }
            return;
          }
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
          if (!done) return;
          unawaited(_save());
          // A live stream ending is a failure after a short grace.
          if (_isLive) _handleFailover(_failover.onCompleted());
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
          _switchGuard.onSwitch(_position, _duration);
          _trackChoices.value = (audio: false, subtitles: false);
          setState(() {
            _queueIndex = i;
            _target = _queue[i];
            _position = Duration.zero;
            _duration = Duration.zero;
          });
          _refreshLabels();
          _syncSystemControls();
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
    unawaited(
      playbackStart(
        firstFrame: _controller.waitUntilFirstFrameRendered,
        positions: _player.stream.position,
      ).then((_) {
        if (mounted) _starting.value = false;
      }),
    );
    unawaited(_open());
  }

  Future<void> _open({Duration? resumeAt}) async {
    // A zap or failover switch supersedes an opening still in
    // flight; only the latest generation may hand media to mpv.
    final generation = ++_openGeneration;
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
      if (!mounted || generation != _openGeneration) return;
      if (_isLive && _sourceCopies.isNotEmpty) {
        _failover.beginAttempt(_target.id);
      }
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
      if (_isLive && generation == _openGeneration) {
        // Buffering may already be on without a fresh stream event.
        _failover.onBuffering(_player.state.buffering);
        if (_player.state.playing) _failover.onPlaying(true);
      }
    } on Object {
      if (!mounted || generation != _openGeneration) return;
      if (_isLive && _sourceCopies.isNotEmpty && !_failed) {
        _errorMessage = genericPlaybackError;
        final decision = _failover.onError(PlaybackErrorKind.unknown);
        _handleFailover(decision);
        // A no-op decision (the attempt never began) still needs
        // the error banner below.
        if (decision.action != SourceFailoverAction.none) return;
      }
      setState(() {
        _failed = true;
        _failedAt = _position;
        _errorMessage = genericPlaybackError;
      });
    }
  }

  /// Starts a fresh failover search for [target]'s channel, trial
  /// order and remembered copy included. Zap and retry reset here.
  void _startFailover(PlaybackTarget target) {
    _pendingErrorKind = null;
    if (target.kind != PlaybackKind.live) {
      _sourceCopies = const [];
      return;
    }
    final copies = target.sourceCopies;
    _sourceCopies = copies.any((c) => c.id == target.id)
        ? copies
        : [target, ...copies];
    int? rememberedCopyId;
    for (final copy in _sourceCopies) {
      if (copy.rememberedSource) rememberedCopyId = copy.id;
    }
    _failover.start(
      copyIds: [for (final copy in _sourceCopies) copy.id],
      initialCopyId: target.id,
      manual: target.manualSource,
      rememberedCopyId: rememberedCopyId,
    );
  }

  void _tickFailover() {
    if (!mounted || !_isLive || _failed) return;
    _handleFailover(_failover.tick());
  }

  /// Acts on an error that arrived while paused or backgrounded,
  /// once playback resumes.
  void _flushPendingError() {
    final kind = _pendingErrorKind;
    if (kind == null || _failed) return;
    _pendingErrorKind = null;
    _handleFailover(_failover.onError(kind));
  }

  /// Carries out one failover decision: reopen, switch copy with
  /// the brief notice, confirm the stable copy, forget a failed
  /// remembered copy, or show the error with its retry.
  void _handleFailover(SourceFailoverDecision decision) {
    if (!mounted) return;
    switch (decision.action) {
      case SourceFailoverAction.none:
        return;
      case SourceFailoverAction.confirmed:
        _target.onSourceConfirmed?.call(_target);
      case SourceFailoverAction.retrySame:
        _reopenSameSource();
      case SourceFailoverAction.tryNext:
        if (decision.forgetRemembered) {
          _target.onSourceForgotten?.call(_target);
        }
        PlaybackTarget? next;
        for (final copy in _sourceCopies) {
          if (copy.id == decision.copyId) next = copy;
        }
        if (next == null) {
          _failoverExhausted(decision);
        } else {
          _switchSource(next);
        }
      case SourceFailoverAction.exhausted:
        if (decision.forgetRemembered) {
          _target.onSourceForgotten?.call(_target);
        }
        _failoverExhausted(decision);
    }
  }

  void _failoverExhausted(SourceFailoverDecision decision) {
    _hideNotice();
    setState(() {
      _failed = true;
      _failedAt = _position;
      if (decision.reason != SourceFailoverReason.error) {
        _errorMessage = 'Esta emisión no responde.';
      }
    });
    _syncSystemControls();
  }

  /// Reopens the current copy silently (transient failure). A short
  /// pause first: on a cold start the network and the provider are
  /// still settling, and reopening in the same instant burns the
  /// one connection retry on the same failure.
  void _reopenSameSource() {
    _trackChoices.value = (audio: false, subtitles: false);
    setState(() {
      _position = Duration.zero;
      _duration = Duration.zero;
      _failed = false;
    });
    _refreshLabels();
    final targetId = _target.id;
    unawaited(
      Future<void>.delayed(const Duration(seconds: 2), () {
        if (mounted && !_failed && _target.id == targetId) {
          unawaited(_open());
        }
      }),
    );
  }

  /// Switches to another copy of the same channel, with the brief
  /// «Probando otra fuente» pill over the controls (never in PiP).
  /// The guide schedule stays: it belongs to the group.
  void _switchSource(PlaybackTarget copy) {
    _trackChoices.value = (audio: false, subtitles: false);
    setState(() {
      _target = copy;
      _position = Duration.zero;
      _duration = Duration.zero;
      _failed = false;
      _noticeQuality = copy.subtitle;
      _showNotice = !_inPip;
    });
    _refreshLabels();
    _syncSystemControls();
    copy.onChannelPlayed?.call(copy);
    if (_showNotice) {
      _noticeTimer?.cancel();
      _noticeTimer = Timer(const Duration(seconds: 4), _hideNotice);
    }
    unawaited(_open());
  }

  void _hideNotice() {
    _noticeTimer?.cancel();
    _noticeTimer = null;
    if (mounted && _showNotice) setState(() => _showNotice = false);
  }

  /// Banner retry: live restarts the trial order from its first
  /// copy with a fresh budget; the rest resume where they were.
  void _retry() {
    if (!_isLive) {
      unawaited(_open(resumeAt: _position > Duration.zero ? _position : null));
      return;
    }
    _hideNotice();
    _recovery.reset();
    final first = _sourceCopies.firstOrNull ?? _target;
    _trackChoices.value = (audio: false, subtitles: false);
    setState(() {
      _target = first;
      _position = Duration.zero;
      _duration = Duration.zero;
      _failed = false;
    });
    _startFailover(first);
    _refreshLabels();
    _syncSystemControls();
    unawaited(_open());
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
    if (!_switchGuard.settled(_position, _duration)) return;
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

  /// Brief confirmation pill for a remote action, never in PiP.
  void _notice(String text) {
    if (_inPip || !mounted) return;
    _remoteNoticeTimer?.cancel();
    setState(() => _remoteNotice = text);
    _remoteNoticeTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _remoteNotice = null);
    });
  }

  /// OK on the remote: toggle pause and the controls together. The
  /// controls are media_kit's, shown and hidden by tapping the
  /// video, so a tap is synthesised on an empty area above the
  /// centre button: the centre third, where a double tap does not
  /// seek.
  void _remotePlayOrPause() {
    final size = MediaQuery.sizeOf(context);
    final position = Offset(size.width / 2, size.height * 0.18);
    GestureBinding.instance
      ..handlePointerEvent(PointerDownEvent(position: position))
      ..handlePointerEvent(PointerUpEvent(position: position));
    unawaited(_player.playOrPause());
    _notice(_playing ? 'Pausa' : 'Reproducir');
  }

  /// Player options for the remote menu key: every control that is
  /// a button on touch stays reachable with the D-pad here. Audio
  /// and subtitles follow the same rule as the control bar: hidden
  /// when there is a single track.
  void _showRemoteOptions() {
    final choices = _trackChoices.value;
    unawaited(
      showActionSheet(
        context,
        title: _target.title,
        actions: [
          if (_isLive)
            SheetAction(
              key: const Key('player-option-channels'),
              icon: Icons.live_tv,
              label: 'Canales',
              onTap: () => unawaited(_showChannels()),
            ),
          if (_isLive)
            SheetAction(
              key: const Key('player-option-guide'),
              icon: Icons.calendar_view_day_outlined,
              label: 'Guía',
              onTap: () => unawaited(_showGuide()),
            ),
          if (choices.audio)
            SheetAction(
              key: const Key('player-option-audio'),
              icon: Icons.graphic_eq,
              label: 'Audio',
              onTap: () => unawaited(_showAudioTracks()),
            ),
          if (choices.subtitles)
            SheetAction(
              key: const Key('player-option-subtitles'),
              icon: Icons.subtitles_outlined,
              label: 'Subtítulos',
              onTap: () => unawaited(_showSubtitleTracks()),
            ),
          SheetAction(
            key: const Key('player-option-fit'),
            icon: Icons.fit_screen_outlined,
            label: 'Ajustar imagen',
            onTap: () => unawaited(_toggleVideoFit()),
          ),
          if (_pipAvailable && !_isTelevision)
            SheetAction(
              key: const Key('player-option-pip'),
              icon: Icons.picture_in_picture_alt_outlined,
              label: 'Ventana flotante',
              onTap: () => unawaited(_enterPip()),
            ),
        ],
      ),
    );
  }

  RemotePlayerActions get _remoteActions => RemotePlayerActions(
    play: () => unawaited(_player.play()),
    pause: () => unawaited(_player.pause()),
    playOrPause: _remotePlayOrPause,
    stop: () {
      unawaited(_player.pause());
      _notice('Pausa');
    },
    seek: (delta) {
      unawaited(_seekBy(delta));
      _notice(delta.isNegative ? '−10 s' : '+10 s');
    },
    volume: (delta) {
      final next = (_player.state.volume + delta).clamp(0.0, 100.0);
      unawaited(_player.setVolume(next));
      _notice('Volumen ${next.round()} %');
    },
    next: () {
      _next();
      _notice(_target.title);
    },
    previous: () {
      _previous();
      _notice(_target.title);
    },
    showChannels: () => unawaited(_showChannels()),
    showGuide: () => unawaited(_showGuide()),
    showOptions: _showRemoteOptions,
  );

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
  /// Picking the group already playing (its representative row
  /// after a failover) changes nothing; any other channel resets
  /// the failover search.
  void _switchChannel(PlaybackTarget channel) {
    if (channel.id == _target.id) return;
    if (channel.sourceGroupId != null &&
        channel.sourceGroupId == _target.sourceGroupId) {
      return;
    }
    _recovery.reset();
    _hideNotice();
    _trackChoices.value = (audio: false, subtitles: false);
    setState(() {
      _target = channel;
      _position = Duration.zero;
      _duration = Duration.zero;
      _failed = false;
    });
    _startFailover(channel);
    _refreshLabels();
    _refreshEpg();
    _syncSystemControls();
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
      currentGroupId: _target.sourceGroupId,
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
      channel: _target,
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
    if (state == AppLifecycleState.resumed) {
      // Failover timers resume with grace; an error or completion
      // that landed while away counts now.
      _failover.resume();
      if (_isLive && _player.state.completed && !_failed) {
        _handleFailover(_failover.onCompleted());
      }
      _flushPendingError();
      // The stream usually died while the app was away: try again
      // right away instead of leaving the error screen up.
      if (_failed) {
        _recovery.reset();
        if (_isLive) {
          _retry();
        } else {
          unawaited(_open(resumeAt: _position));
        }
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // In PiP playback carries on in the floating window, so its
      // lifecycle pause must not suspend the failover timers.
      if (!_inPip) _failover.suspend();
    }
  }

  @override
  void dispose() {
    if (_pipAvailable) {
      _pip.setHandlers();
      unawaited(_pip.setAutoEnter(enabled: false, aspectRatio: _pipAspect));
    }
    if (_isDesktop) unawaited(_mediaControls.clear());
    WidgetsBinding.instance.removeObserver(this);
    _saveTimer?.cancel();
    _remoteNoticeTimer?.cancel();
    // Clear the media session and the keep-screen-on flag.
    unawaited(
      _pip.setPlaying(playing: false, aspectRatio: _pipAspect, title: ''),
    );
    _failoverTimer?.cancel();
    _noticeTimer?.cancel();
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
    _starting.dispose();
    _buffering.dispose();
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

  Future<void> _loadTelevision() async {
    if (!_pipAvailable) return;
    final television = await _pip.isTelevision();
    if (!mounted || television == _isTelevision) return;
    setState(() => _isTelevision = television);
    _syncSystemControls();
  }

  /// Keeps what the system shows about the playback in step.
  void _syncSystemControls() {
    if (_isDesktop) {
      unawaited(
        _mediaControls.update(
          playing: _playing,
          hasPrevious: _hasPreviousEpisode,
          hasNext: _hasNextEpisode,
          title: _target.title,
          subtitle: _target.subtitle,
        ),
      );
    }
    if (!_pipAvailable) return;
    unawaited(
      _pip.setAutoEnter(
        enabled: _playing && !_failed && !_isTelevision,
        aspectRatio: _pipAspect,
      ),
    );
    // The pause/play button follows the playback state; series also
    // get previous/next episode buttons, like YouTube. The same call
    // carries the media session metadata and keeps the screen on
    // while playing.
    unawaited(
      _pip.setPlaying(
        playing: _playing,
        aspectRatio: _pipAspect,
        hasPrevious: _hasPreviousEpisode,
        hasNext: _hasNextEpisode,
        title: _target.title,
        subtitle: _target.subtitle,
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
      isAndroid: _pipAvailable && !_isTelevision,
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
      child: RemotePlayerShortcuts(
        actions: _remoteActions,
        isLive: _isLive,
        // Windows uses the desktop shortcuts listed in Help.
        enabled: !_isDesktop,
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
                  onPreviousChannel: _previous,
                  onNextChannel: _next,
                  onSubtitles: () => unawaited(_showSubtitleTracks()),
                  onAudio: () => unawaited(_showAudioTracks()),
                  onToggleFit: () => unawaited(_toggleVideoFit()),
                  download: _downloadSlot(),
                  initialVolume: start.volume,
                  initialBrightness: start.brightness,
                  onVolumeChanged: (value) => unawaited(_setVolume(value)),
                  onBrightnessChanged: (value) =>
                      unawaited(_setBrightness(value)),
                  onPictureInPicture: _pipAvailable && !_isTelevision
                      ? () => unawaited(_enterPip())
                      : null,
                  child: Video(controller: _controller, fit: fit),
                ),
              if (!_isDesktop && !_failed)
                PlayerSpinner(starting: _starting, buffering: _buffering),
              if (_showNotice && !_inPip && !_failed)
                Positioned.fill(
                  child: IgnorePointer(
                    child: SafeArea(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          // Below the top control bar, over the video.
                          padding: const EdgeInsets.only(top: 64),
                          child: SourceFailoverNotice(
                            qualityLabel: _noticeQuality,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (_failed)
                PlaybackErrorBanner(
                  message: _errorMessage,
                  onRetry: _retry,
                  onBack: _exitPlayer,
                ),
              if (_remoteNotice case final notice? when !_inPip)
                Positioned.fill(
                  child: IgnorePointer(
                    child: SafeArea(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 64),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Text(
                                notice,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
