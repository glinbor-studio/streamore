import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/player/domain/playback_error.dart';

void main() {
  group('describePlaybackError', () {
    test('explains a rejected connection', () {
      for (final raw in [
        'HTTP error 403 Forbidden',
        'Server returned 401 Unauthorized (authorization failed)',
        'http: access denied',
      ]) {
        expect(describePlaybackError(raw), contains('rechazó'), reason: raw);
      }
    });

    test('explains missing content', () {
      for (final raw in ['HTTP error 404 Not Found', 'File not found']) {
        expect(
          describePlaybackError(raw),
          contains('no tiene este contenido'),
          reason: raw,
        );
      }
    });

    test('explains a lost connection', () {
      for (final raw in [
        'tcp: ffurl_read returned 0xdde8d9',
        'Connection timed out',
        'Network is unreachable',
      ]) {
        expect(describePlaybackError(raw), contains('conexión'), reason: raw);
      }
    });

    test('explains an unsupported format', () {
      for (final raw in [
        'Failed to recognize file format.',
        'Could not open codec',
        'Unsupported codec',
      ]) {
        expect(describePlaybackError(raw), contains('formato'), reason: raw);
      }
    });

    test('falls back to a generic message for anything else', () {
      expect(describePlaybackError(null), genericPlaybackError);
      expect(describePlaybackError(''), genericPlaybackError);
      expect(describePlaybackError('something odd'), genericPlaybackError);
    });

    test('never repeats the raw text, which may hold the stream URL', () {
      const raw = 'Failed to open http://host/live/someuser/secretpass/12.ts';

      final text = describePlaybackError(raw);

      expect(text, genericPlaybackError);
      expect(text, isNot(contains('secretpass')));
    });

    test('does not read a number inside the stream URL as a status', () {
      const raw = 'Failed to open http://host/live/user/pass/404.ts';

      expect(describePlaybackError(raw), genericPlaybackError);
    });
  });

  group('classifyPlaybackError', () {
    test('classifies the causes the failover policy acts on', () {
      expect(
        classifyPlaybackError('HTTP error 404 Not Found'),
        PlaybackErrorKind.missing,
      );
      expect(
        classifyPlaybackError('Server returned 401 Unauthorized'),
        PlaybackErrorKind.denied,
      );
      expect(
        classifyPlaybackError('HTTP error 403 Forbidden'),
        PlaybackErrorKind.denied,
      );
      expect(
        classifyPlaybackError('Failed to recognize file format.'),
        PlaybackErrorKind.format,
      );
      expect(
        classifyPlaybackError('Connection timed out'),
        PlaybackErrorKind.connection,
      );
      expect(
        classifyPlaybackError('Failed to connect to host'),
        PlaybackErrorKind.connection,
      );
      expect(classifyPlaybackError('something odd'), PlaybackErrorKind.unknown);
      expect(classifyPlaybackError(null), PlaybackErrorKind.unknown);
    });

    test('does not read a number inside the stream URL as a status', () {
      expect(
        classifyPlaybackError(
          'Failed to open http://host/live/user/pass/403.ts',
        ),
        PlaybackErrorKind.unknown,
      );
    });
  });
}
