import 'package:meta/meta.dart';
import 'package:streamora/features/player/domain/playback_error.dart';

/// What the player should do after a failover signal.
enum SourceFailoverAction {
  /// Keep playing the current copy.
  none,

  /// Reopen the current copy once (transient connection or freeze).
  retrySame,

  /// Move on to the next untried copy.
  tryNext,

  /// No copy is left to try within the attempt and time budget.
  exhausted,

  /// The current copy played stably and can be remembered.
  confirmed,
}

/// Why a [SourceFailoverDecision] was taken.
enum SourceFailoverReason {
  /// No failure; the decision is a plain confirmation or a no-op.
  none,

  /// The player reported an error.
  error,

  /// No first frame arrived in time.
  noFrame,

  /// Buffering with a stopped position for too long.
  freeze,

  /// A live stream reported completion and did not recover.
  completed,

  /// The copy played stably for the confirmation window.
  stable,
}

/// One decision of [SourceFailover] for the player to act on.
@immutable
class SourceFailoverDecision {
  /// Creates a decision.
  const new({
    required this.action,
    this.copyId,
    this.reason = SourceFailoverReason.none,
    this.forgetRemembered = false,
  });

  /// The do-nothing decision.
  static const none = SourceFailoverDecision(action: SourceFailoverAction.none);

  /// What to do.
  final SourceFailoverAction action;

  /// Copy to open for retry/try-next, or the confirmed copy.
  final int? copyId;

  /// Why the decision was taken.
  final SourceFailoverReason reason;

  /// True when the copy that just failed was the remembered one and
  /// the memory of it should be dropped.
  final bool forgetRemembered;
}

enum _Suspension { pause, background }

/// Pure policy that walks the copies of one live channel when the
/// playing copy fails.
///
/// The player feeds it the media_kit signals (position, buffer,
/// buffering, playing, error, completed) and a periodic [tick], and
/// acts on the decisions: reopen the same copy once for a transient
/// connection error or a freeze, otherwise move to the next untried
/// copy, and give up after [maxAttempts] openings or a
/// [searchWindow] without a stable copy, so copies never loop.
///
/// A copy is healthy once its position advances [healthyAdvance];
/// that refills the one connection retry. Thirty stable seconds
/// confirm the copy as the one to remember. Pause and background
/// suspend every timer, and resuming grants a [resumeGrace] before
/// any deadline can fire. The clock is injectable for tests.
class SourceFailover {
  /// Creates a policy reading time from [clock] (wall clock default).
  new({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  /// Openings allowed in one search for a working copy.
  static const maxAttempts = 6;

  /// How long one search for a working copy may take.
  static const searchWindow = Duration(seconds: 90);

  /// Position advance that marks a copy healthy.
  static const healthyAdvance = Duration(seconds: 2);

  /// First-frame wait for the first copy.
  static const firstFrameWait = Duration(seconds: 8);

  /// First-frame wait for the first copy while its buffer advances.
  static const firstFrameWaitBuffering = Duration(seconds: 15);

  /// First-frame wait for every later copy.
  static const nextFrameWait = Duration(seconds: 10);

  /// Buffering with a stopped position that counts as a freeze.
  static const freezeWait = Duration(seconds: 12);

  /// Freezes inside [freezeWindow] that skip without reopening.
  static const maxFreezes = 3;

  /// Window the freeze count is measured over.
  static const freezeWindow = Duration(minutes: 5);

  /// Grace after a live stream completes before it counts as failed.
  static const completedGrace = Duration(seconds: 2);

  /// Stable playback that confirms a copy as the remembered one.
  static const stableWait = Duration(seconds: 30);

  /// Grace after resuming before deadlines can fire.
  static const resumeGrace = Duration(seconds: 10);

  final DateTime Function() _clock;

  List<int> _copyIds = const [];
  int? _currentCopyId;
  bool _manual = false;
  int? _rememberedCopyId;
  final Set<int> _triedCopyIds = {};
  int _attemptCount = 0;
  DateTime? _episodeStartedAt;
  DateTime? _attemptStartedAt;
  bool _awaitingBegin = true;
  bool _exhausted = false;

  bool _healthy = false;
  bool _confirmedAttempt = false;
  Duration? _positionBaseline;
  Duration? _lastPosition;
  DateTime? _lastAdvanceAt;
  DateTime? _stableSince;

  bool _buffering = false;
  DateTime? _bufferingSince;
  Duration? _bufferBaseline;
  double? _bufferPercentageBaseline;
  bool _bufferAdvanced = false;

  bool _connectionRetried = false;
  bool _freezeReopened = false;
  final List<DateTime> _freezeTimes = [];

  DateTime? _completedDeadline;
  Duration _completedPosition = Duration.zero;

  bool _playing = false;
  bool _playingSeen = false;
  final Set<_Suspension> _suspensions = {};
  DateTime? _suspendedAt;
  DateTime? _graceUntil;

  /// Copy currently playing or about to open.
  int? get currentCopyId => _currentCopyId;

  /// Openings spent in the current search.
  int get attemptCount => _attemptCount;

  /// Copies already tried in this channel session, in trial order.
  List<int> get triedCopyIds => [
    for (final id in _copyIds)
      if (_triedCopyIds.contains(id)) id,
  ];

  /// Whether the current copy's position advanced [healthyAdvance].
  bool get isHealthy => _healthy;

  /// Whether the search gave up; only [start] revives the policy.
  bool get isExhausted => _exhausted;

  /// Whether pause or background currently suspends the timers.
  bool get isSuspended => _suspensions.isNotEmpty;

  /// Whether the user picked the starting copy by hand.
  bool get manual => _manual;

  /// Starts a fresh search over [copyIds] in trial order, opening
  /// [initialCopyId] first. [manual] marks a hand-picked start;
  /// [rememberedCopyId] is the copy remembered from earlier, dropped
  /// from memory if it is the one that fails.
  void start({
    required List<int> copyIds,
    required int initialCopyId,
    bool manual = false,
    int? rememberedCopyId,
  }) {
    _copyIds = [
      initialCopyId,
      for (final id in copyIds)
        if (id != initialCopyId) id,
    ];
    _currentCopyId = initialCopyId;
    _manual = manual;
    _rememberedCopyId = rememberedCopyId;
    _triedCopyIds
      ..clear()
      ..add(initialCopyId);
    _attemptCount = 0;
    _episodeStartedAt = null;
    _attemptStartedAt = null;
    _awaitingBegin = true;
    _exhausted = false;
    _connectionRetried = false;
    _freezeReopened = false;
    _freezeTimes.clear();
    _playing = false;
    _playingSeen = false;
    _suspensions.clear();
    _suspendedAt = null;
    _graceUntil = null;
    _resetAttemptSignals();
  }

  /// Marks [copyId] as opening now; deadlines run from here. The
  /// player calls this for the first copy and after every retry or
  /// copy change the policy asked for.
  void beginAttempt(int copyId) {
    if (_exhausted) return;
    _currentCopyId = copyId;
    _triedCopyIds.add(copyId);
    _awaitingBegin = false;
    _attemptCount++;
    _episodeStartedAt ??= _clock();
    _attemptStartedAt = _clock();
    _resetAttemptSignals();
  }

  void _resetAttemptSignals() {
    _healthy = false;
    _confirmedAttempt = false;
    _positionBaseline = null;
    _lastPosition = null;
    _lastAdvanceAt = null;
    _stableSince = null;
    _buffering = false;
    _bufferingSince = null;
    _bufferBaseline = null;
    _bufferPercentageBaseline = null;
    _bufferAdvanced = false;
    _completedDeadline = null;
  }

  bool get _inactive => _awaitingBegin || _exhausted || isSuspended;

  /// Feeds the playback [position].
  SourceFailoverDecision onPosition(Duration position) {
    if (_inactive) return SourceFailoverDecision.none;
    final now = _clock();
    if (_completedDeadline != null &&
        position > _completedPosition + const Duration(milliseconds: 500)) {
      // The stream carried on after all; completion was a hiccup.
      _completedDeadline = null;
    }
    _positionBaseline ??= position;
    final last = _lastPosition;
    if (last == null || position > last) {
      _lastPosition = position;
      _lastAdvanceAt = now;
    } else if (position < last - const Duration(seconds: 5)) {
      // The live edge restarted under us; measure from here.
      _positionBaseline = position;
      _lastPosition = position;
      _lastAdvanceAt = now;
    }
    if (!_healthy && position >= _positionBaseline! + healthyAdvance) {
      _healthy = true;
      _stableSince = now;
      _lastAdvanceAt = now;
      // Healthy playback refills the one connection retry.
      _connectionRetried = false;
    }
    return _maybeConfirm(now);
  }

  /// Feeds the buffered position; an advancing buffer stretches the
  /// first copy's first-frame wait.
  void onBuffer(Duration buffer) {
    if (_inactive || _healthy) return;
    final baseline = _bufferBaseline;
    if (baseline == null) {
      _bufferBaseline = buffer;
    } else if (buffer > baseline) {
      _bufferAdvanced = true;
    }
  }

  /// Feeds the buffering percentage, like [onBuffer].
  void onBufferPercentage(double percentage) {
    if (_inactive || _healthy) return;
    final baseline = _bufferPercentageBaseline;
    if (baseline == null) {
      _bufferPercentageBaseline = percentage;
    } else if (percentage > baseline + 0.1) {
      _bufferAdvanced = true;
    }
  }

  /// Feeds the buffering flag.
  void onBuffering(bool buffering) {
    if (_awaitingBegin || _exhausted) return;
    _buffering = buffering;
    _bufferingSince = buffering ? (_bufferingSince ?? _clock()) : null;
  }

  /// Feeds the playing flag. Pausing suspends the timers; resuming
  /// grants [resumeGrace]. The not-yet-playing state of a fresh
  /// opening is not a pause.
  void onPlaying(bool playing) {
    if (playing) {
      _playing = true;
      _playingSeen = true;
      _resume(_Suspension.pause);
    } else {
      _playing = false;
      // A completed stream also reports not playing; that is the
      // completion grace's business, not a user pause.
      if (_playingSeen && !_awaitingBegin && _completedDeadline == null) {
        _suspend(_Suspension.pause);
      }
    }
  }

  /// Suspends the timers while the app is in the background.
  void suspend() => _suspend(_Suspension.background);

  /// Resumes after the background, with [resumeGrace] of grace.
  void resume() => _resume(_Suspension.background);

  void _suspend(_Suspension reason) {
    if (_suspensions.isEmpty) _suspendedAt = _clock();
    _suspensions.add(reason);
  }

  void _resume(_Suspension reason) {
    if (!_suspensions.remove(reason) || _suspensions.isNotEmpty) return;
    final now = _clock();
    final suspendedAt = _suspendedAt;
    _suspendedAt = null;
    if (suspendedAt == null) return;
    final shift = now.difference(suspendedAt);
    _attemptStartedAt = _attemptStartedAt?.add(shift);
    _episodeStartedAt = _episodeStartedAt?.add(shift);
    _stableSince = _stableSince?.add(shift);
    _completedDeadline = _completedDeadline?.add(shift);
    // A freeze is measured from the resume, not from before the
    // pause: the stream gets its full wait to come back.
    if (_buffering) _bufferingSince = now;
    if (_healthy) _lastAdvanceAt = now;
    _graceUntil = now.add(resumeGrace);
  }

  /// Feeds a player error of [kind]. Denied, missing and format
  /// errors skip the copy; a connection error reopens it once.
  SourceFailoverDecision onError(PlaybackErrorKind kind) {
    if (_inactive) return SourceFailoverDecision.none;
    return switch (kind) {
      PlaybackErrorKind.denied ||
      PlaybackErrorKind.missing ||
      PlaybackErrorKind.format => _fail(
        SourceFailoverReason.error,
        retrySame: false,
      ),
      PlaybackErrorKind.connection || PlaybackErrorKind.unknown =>
        _connectionRetried
            ? _fail(SourceFailoverReason.error, retrySame: false)
            : _retryConnection(),
    };
  }

  SourceFailoverDecision _retryConnection() {
    _connectionRetried = true;
    return _fail(SourceFailoverReason.error, retrySame: true);
  }

  /// Feeds a completed event. In live TV that is a failure unless
  /// the position carries on within [completedGrace].
  SourceFailoverDecision onCompleted() {
    if (_inactive || _completedDeadline != null) {
      return SourceFailoverDecision.none;
    }
    _completedDeadline = _clock().add(completedGrace);
    _completedPosition = _lastPosition ?? _positionBaseline ?? Duration.zero;
    return SourceFailoverDecision.none;
  }

  /// Periodic check of the time-based failures: no first frame,
  /// freeze, completed grace and stable confirmation.
  SourceFailoverDecision tick() {
    if (_inactive) return SourceFailoverDecision.none;
    final now = _clock();
    final grace = _graceUntil;
    if (grace != null && now.isBefore(grace)) {
      return SourceFailoverDecision.none;
    }
    final completed = _completedDeadline;
    if (completed != null && !now.isBefore(completed)) {
      return _fail(SourceFailoverReason.completed, retrySame: false);
    }
    if (!_healthy) {
      final started = _attemptStartedAt;
      if (started != null && !now.isBefore(_frameDeadline(started))) {
        return _fail(SourceFailoverReason.noFrame, retrySame: false);
      }
      return SourceFailoverDecision.none;
    }
    if (_buffering && _playing) {
      final since = _freezeSince();
      if (since != null && now.difference(since) >= freezeWait) {
        return _freeze(now);
      }
    }
    return _maybeConfirm(now);
  }

  DateTime _frameDeadline(DateTime started) {
    final wait = _attemptCount <= 1
        ? (_bufferAdvanced ? firstFrameWaitBuffering : firstFrameWait)
        : nextFrameWait;
    final deadline = started.add(wait);
    final grace = _graceUntil;
    return grace != null && grace.isAfter(deadline) ? grace : deadline;
  }

  DateTime? _freezeSince() {
    final buffering = _bufferingSince;
    final advance = _lastAdvanceAt;
    if (buffering == null) return null;
    if (advance == null) return buffering;
    return buffering.isAfter(advance) ? buffering : advance;
  }

  SourceFailoverDecision _freeze(DateTime now) {
    _freezeTimes
      ..removeWhere((t) => now.difference(t) > freezeWindow)
      ..add(now);
    if (_freezeTimes.length >= maxFreezes || _freezeReopened) {
      return _fail(SourceFailoverReason.freeze, retrySame: false);
    }
    _freezeReopened = true;
    return _fail(SourceFailoverReason.freeze, retrySame: true);
  }

  SourceFailoverDecision _maybeConfirm(DateTime now) {
    final stableSince = _stableSince;
    final lastAdvance = _lastAdvanceAt;
    if (!_healthy ||
        _confirmedAttempt ||
        _buffering ||
        stableSince == null ||
        lastAdvance == null ||
        now.difference(stableSince) < stableWait ||
        now.difference(lastAdvance) > const Duration(seconds: 3)) {
      return SourceFailoverDecision.none;
    }
    _confirmedAttempt = true;
    _rememberedCopyId = _currentCopyId;
    // A stable copy ends the search: later trouble starts a fresh
    // budget, but tried copies stay tried for this channel.
    _attemptCount = 0;
    _episodeStartedAt = null;
    _connectionRetried = false;
    _freezeReopened = false;
    return SourceFailoverDecision(
      action: SourceFailoverAction.confirmed,
      copyId: _currentCopyId,
      reason: SourceFailoverReason.stable,
    );
  }

  SourceFailoverDecision _fail(
    SourceFailoverReason reason, {
    required bool retrySame,
  }) {
    final failedCopyId = _currentCopyId;
    final forget = failedCopyId != null && failedCopyId == _rememberedCopyId;
    final episode = _episodeStartedAt;
    final windowClosed =
        episode != null && _clock().difference(episode) >= searchWindow;
    if (_attemptCount >= maxAttempts || windowClosed) {
      _exhausted = true;
      _awaitingBegin = true;
      return SourceFailoverDecision(
        action: SourceFailoverAction.exhausted,
        copyId: failedCopyId,
        reason: reason,
        forgetRemembered: forget,
      );
    }
    _completedDeadline = null;
    if (retrySame) {
      _awaitingBegin = true;
      return SourceFailoverDecision(
        action: SourceFailoverAction.retrySame,
        copyId: failedCopyId,
        reason: reason,
      );
    }
    for (final id in _copyIds) {
      if (_triedCopyIds.contains(id)) continue;
      _currentCopyId = id;
      _triedCopyIds.add(id);
      _awaitingBegin = true;
      _connectionRetried = false;
      _freezeReopened = false;
      return SourceFailoverDecision(
        action: SourceFailoverAction.tryNext,
        copyId: id,
        reason: reason,
        forgetRemembered: forget,
      );
    }
    _exhausted = true;
    _awaitingBegin = true;
    return SourceFailoverDecision(
      action: SourceFailoverAction.exhausted,
      copyId: failedCopyId,
      reason: reason,
      forgetRemembered: forget,
    );
  }
}
