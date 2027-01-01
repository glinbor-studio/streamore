import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/episode_label.dart';

PlaybackTarget _episode(int id, String? subtitle) => PlaybackTarget(
  kind: PlaybackKind.episode,
  id: id,
  title: 'Series',
  url: 'http://x/$id',
  subtitle: subtitle,
);

void main() {
  group('episode parsing', () {
    test('reads the episode number and the title from the subtitle', () {
      final target = _episode(1, 'S1 E3 · The Pilot');

      expect(episodeNumber(target), '3');
      expect(episodeTitle(target), 'The Pilot');
    });

    test('keeps separators that are part of the title', () {
      expect(episodeTitle(_episode(1, 'S1 E3 · A · B')), 'A · B');
    });

    test('returns null when the subtitle has no episode data', () {
      expect(episodeNumber(_episode(1, null)), isNull);
      expect(episodeTitle(_episode(1, 'S1 E3')), isNull);
    });
  });

  group('episodeLabel', () {
    test('combines number and title', () {
      expect(
        episodeLabel(_episode(1, 'S1 E3 · The Pilot')),
        // The series first: the number and title alone did not say which.
        'Series · Ep. 3: The Pilot',
      );
    });

    test('falls back to the number alone', () {
      expect(episodeLabel(_episode(1, 'S1 E3')), 'Series · Ep. 3');
    });

    test('shows the title for movies and live channels', () {
      const movie = PlaybackTarget(
        kind: PlaybackKind.movie,
        id: 1,
        title: 'Movie',
        url: 'http://x/1',
        subtitle: 'E3',
      );
      const live = PlaybackTarget(
        kind: PlaybackKind.live,
        id: 2,
        title: 'News 24',
        url: 'http://x/2',
      );

      expect(episodeLabel(movie), 'Movie');
      expect(episodeLabel(live), 'News 24');
    });

    test('falls back to the title for episodes without a number', () {
      expect(episodeLabel(_episode(1, 'Special')), 'Series');
    });
  });

  group('EpisodeLabels', () {
    final one = _episode(1, 'S1 E1 · One');
    final two = _episode(2, 'S1 E2 · Two');
    final three = _episode(3, 'S1 E3 · Three');

    test('describes the current, previous and next episodes', () {
      final labels = EpisodeLabels.of(two, previous: one, next: three);

      expect(labels.current, 'Series · Ep. 2: Two');
      expect(labels.previous, '1');
      expect(labels.next, '3');
    });

    test('leaves the ends of the queue empty', () {
      final first = EpisodeLabels.of(one, next: two);
      expect(first.previous, isNull);
      expect(first.next, '2');

      expect(EpisodeLabels.of(three, previous: two).next, isNull);
    });

    test('knows its neighbours even without an episode number', () {
      final unnumbered = _episode(9, null);
      final first = EpisodeLabels.of(one, next: unnumbered);

      expect(first.hasPrevious, isFalse);
      expect(first.hasNext, isTrue);
      expect(first.next, isNull);
      expect(first, isNot(EpisodeLabels.of(one)));
    });

    test('compares by value so the notifier only fires on real changes', () {
      expect(
        EpisodeLabels.of(one, next: two),
        EpisodeLabels.of(one, next: two),
      );
      expect(
        EpisodeLabels.of(one, next: two),
        isNot(EpisodeLabels.of(two, previous: one, next: three)),
      );
    });
  });
}
