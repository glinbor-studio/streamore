import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/player/domain/playback_error.dart';
import 'package:streamora/features/player/domain/source_failover.dart';

void main() {
  group('SourceFailover', () {
    late DateTime now;
    late SourceFailover failover;

    setUp(() {
      now = DateTime(2026, 12, 23, 12);
      failover = SourceFailover(clock: () => now);
    });

    void advance(Duration duration) => now = now.add(duration);

    void start({
      List<int> copies = const [1, 2, 3],
      int initial = 1,
      bool manual = false,
      int? remembered,
    }) {
      failover
        ..start(
          copyIds: copies,
          initialCopyId: initial,
          manual: manual,
          rememberedCopyId: remembered,
        )
        ..beginAttempt(initial);
    }

    void becomeHealthy({Duration position = Duration.zero}) {
      failover.onPosition(position);
      advance(const Duration(seconds: 2));
      final decision = failover.onPosition(
        position + const Duration(seconds: 2),
      );
      expect(decision.action, SourceFailoverAction.none);
      expect(failover.isHealthy, isTrue);
    }

    test('definitive errors skip straight to the next copy', () {
      for (final kind in [
        PlaybackErrorKind.denied,
        PlaybackErrorKind.missing,
        PlaybackErrorKind.format,
      ]) {
        start(remembered: 1);
        final decision = failover.onError(kind);

        expect(decision.action, SourceFailoverAction.tryNext, reason: '$kind');
        expect(decision.copyId, 2);
        expect(decision.forgetRemembered, isTrue);
        // Duplicate error events for the dead attempt change nothing.
        expect(failover.onError(kind).action, SourceFailoverAction.none);
      }
    });

    test('a connection error retries the same copy once, then skips', () {
      start();

      var decision = failover.onError(PlaybackErrorKind.connection);
      expect(decision.action, SourceFailoverAction.retrySame);
      expect(decision.copyId, 1);
      failover.beginAttempt(1);

      decision = failover.onError(PlaybackErrorKind.connection);
      expect(decision.action, SourceFailoverAction.tryNext);
      expect(decision.copyId, 2);
    });

    test('position advancing two seconds refills the connection retry', () {
      start();
      expect(
        failover.onError(PlaybackErrorKind.connection).action,
        SourceFailoverAction.retrySame,
      );
      failover.beginAttempt(1);
      becomeHealthy();

      expect(
        failover.onError(PlaybackErrorKind.connection).action,
        SourceFailoverAction.retrySame,
      );
    });

    test('no first frame in eight seconds tries the next copy', () {
      start();
      advance(const Duration(seconds: 7));
      expect(failover.tick().action, SourceFailoverAction.none);

      advance(const Duration(seconds: 1));
      final decision = failover.tick();
      expect(decision.action, SourceFailoverAction.tryNext);
      expect(decision.copyId, 2);
      expect(decision.reason, SourceFailoverReason.noFrame);
    });

    test('an advancing buffer stretches the first wait to fifteen', () {
      start();
      failover.onBuffer(Duration.zero);
      advance(const Duration(seconds: 3));
      failover.onBuffer(const Duration(seconds: 4));
      advance(const Duration(seconds: 5));

      expect(failover.tick().action, SourceFailoverAction.none);
      advance(const Duration(seconds: 7));
      expect(failover.tick().action, SourceFailoverAction.tryNext);
    });

    test('later copies get ten seconds for a first frame', () {
      start();
      advance(const Duration(seconds: 8));
      final decision = failover.tick();
      failover
        ..beginAttempt(decision.copyId!)
        ..onBuffer(Duration.zero);
      advance(const Duration(seconds: 2));
      failover.onBuffer(const Duration(seconds: 5));
      advance(const Duration(seconds: 7));

      expect(failover.tick().action, SourceFailoverAction.none);
      advance(const Duration(seconds: 1));
      expect(failover.tick().copyId, 3);
    });

    test('a freeze reopens once and a second freeze skips', () {
      start();
      becomeHealthy();
      failover
        ..onPlaying(true)
        ..onBuffering(true);
      advance(const Duration(seconds: 11));
      expect(failover.tick().action, SourceFailoverAction.none);

      advance(const Duration(seconds: 1));
      var decision = failover.tick();
      expect(decision.action, SourceFailoverAction.retrySame);
      expect(decision.reason, SourceFailoverReason.freeze);
      failover.beginAttempt(1);
      becomeHealthy(position: const Duration(seconds: 30));
      failover
        ..onPlaying(true)
        ..onBuffering(true);
      advance(const Duration(seconds: 12));

      decision = failover.tick();
      expect(decision.action, SourceFailoverAction.tryNext);
      expect(decision.copyId, 2);
    });

    test('position moving while buffering is not a freeze', () {
      start();
      becomeHealthy();
      failover
        ..onPlaying(true)
        ..onBuffering(true);
      for (var i = 1; i <= 15; i++) {
        advance(const Duration(seconds: 1));
        failover.onPosition(Duration(seconds: 2 + i));
      }

      expect(failover.tick().action, SourceFailoverAction.none);
    });

    test('the third freeze in five minutes skips without reopening', () {
      start(copies: const [1, 2, 3, 4]);
      becomeHealthy();
      failover.onPlaying(true);

      SourceFailoverDecision freeze() {
        failover.onBuffering(true);
        advance(const Duration(seconds: 12));
        return failover.tick();
      }

      expect(freeze().action, SourceFailoverAction.retrySame);
      failover.beginAttempt(1);
      becomeHealthy(position: const Duration(seconds: 20));
      failover.onPlaying(true);
      var decision = freeze();
      expect(decision.action, SourceFailoverAction.tryNext);
      failover.beginAttempt(decision.copyId!);
      becomeHealthy(position: const Duration(seconds: 40));
      failover.onPlaying(true);

      decision = freeze();
      expect(decision.action, SourceFailoverAction.tryNext);
      expect(decision.copyId, 3);
    });

    test('live completed is a failure after a two second grace', () {
      start();
      becomeHealthy();
      failover.onPlaying(true);
      expect(failover.onCompleted().action, SourceFailoverAction.none);
      advance(const Duration(seconds: 1));
      expect(failover.tick().action, SourceFailoverAction.none);

      advance(const Duration(seconds: 1));
      final decision = failover.tick();
      expect(decision.action, SourceFailoverAction.tryNext);
      expect(decision.reason, SourceFailoverReason.completed);
    });

    test('position moving after completed cancels the failure', () {
      start();
      becomeHealthy();
      failover
        ..onPlaying(true)
        ..onCompleted();
      advance(const Duration(seconds: 1));
      failover.onPosition(const Duration(seconds: 4));
      advance(const Duration(seconds: 2));

      expect(failover.tick().action, SourceFailoverAction.none);
    });

    test('attempts are capped at six with no copy tried twice', () {
      start(copies: const [1, 2, 3, 4, 5, 6, 7, 8]);
      final tried = <int>[1];
      for (var i = 0; i < 5; i++) {
        final decision = failover.onError(PlaybackErrorKind.missing);
        expect(decision.action, SourceFailoverAction.tryNext);
        tried.add(decision.copyId!);
        failover.beginAttempt(decision.copyId!);
      }

      final decision = failover.onError(PlaybackErrorKind.missing);
      expect(decision.action, SourceFailoverAction.exhausted);
      expect(tried.toSet(), hasLength(6));
      expect(failover.attemptCount, 6);
      expect(
        failover.onError(PlaybackErrorKind.missing).action,
        SourceFailoverAction.none,
      );
    });

    test('the search window closes after ninety seconds', () {
      start();
      becomeHealthy();
      failover.onPlaying(true);
      // Freeze and reopen inside the window, then let the reopened
      // attempt hang past the ninety second mark.
      advance(const Duration(seconds: 70));
      failover.onBuffering(true);
      advance(const Duration(seconds: 12));
      final reopen = failover.tick();
      expect(reopen.action, SourceFailoverAction.retrySame);
      failover.beginAttempt(1);
      advance(const Duration(seconds: 10));

      expect(failover.tick().action, SourceFailoverAction.exhausted);
    });

    test('thirty stable seconds confirm the copy once', () {
      start();
      becomeHealthy();
      failover.onPlaying(true);
      for (var i = 1; i <= 29; i++) {
        advance(const Duration(seconds: 1));
        expect(
          failover.onPosition(Duration(seconds: 2 + i)).action,
          SourceFailoverAction.none,
        );
      }
      advance(const Duration(seconds: 1));
      final decision = failover.onPosition(const Duration(seconds: 32));

      expect(decision.action, SourceFailoverAction.confirmed);
      expect(decision.copyId, 1);
      advance(const Duration(seconds: 1));
      expect(
        failover.onPosition(const Duration(seconds: 33)).action,
        SourceFailoverAction.none,
      );
    });

    test('a confirmed copy that later fails is forgotten', () {
      start();
      becomeHealthy();
      failover.onPlaying(true);
      for (var i = 1; i <= 30; i++) {
        advance(const Duration(seconds: 1));
        failover.onPosition(Duration(seconds: 2 + i));
      }

      final decision = failover.onError(PlaybackErrorKind.missing);
      expect(decision.action, SourceFailoverAction.tryNext);
      expect(decision.forgetRemembered, isTrue);
    });

    test('pause suspends timers and resume grants ten seconds', () {
      start();
      failover.onPlaying(true);
      advance(const Duration(seconds: 6));
      failover.onPlaying(false);
      advance(const Duration(minutes: 5));
      expect(failover.tick().action, SourceFailoverAction.none);

      failover.onPlaying(true);
      advance(const Duration(seconds: 9));
      expect(failover.tick().action, SourceFailoverAction.none);
      advance(const Duration(seconds: 1));
      expect(failover.tick().action, SourceFailoverAction.tryNext);
    });

    test('background suspends and resume grants ten seconds', () {
      start();
      becomeHealthy();
      failover
        ..onPlaying(true)
        ..onBuffering(true);
      advance(const Duration(seconds: 6));
      failover.suspend();
      advance(const Duration(minutes: 5));
      expect(failover.tick().action, SourceFailoverAction.none);

      failover.resume();
      advance(const Duration(seconds: 11));
      expect(failover.tick().action, SourceFailoverAction.none);
      advance(const Duration(seconds: 1));
      expect(failover.tick().action, SourceFailoverAction.retrySame);
    });

    test('a manual copy failing does not forget the remembered one', () {
      start(initial: 2, copies: const [2, 1, 3], manual: true, remembered: 1);

      final decision = failover.onError(PlaybackErrorKind.missing);
      expect(decision.copyId, 1);
      expect(decision.forgetRemembered, isFalse);
    });

    test('restarting clears attempts and tried copies', () {
      start();
      failover.onError(PlaybackErrorKind.missing);
      start();

      expect(failover.attemptCount, 1);
      expect(failover.currentCopyId, 1);
      expect(failover.onError(PlaybackErrorKind.missing).copyId, 2);
    });
  });
}
