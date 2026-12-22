import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/player/presentation/track_choices.dart';

void main() {
  test('no track or a single track offers no choice', () {
    expect(trackChoices(audioTracks: 0, subtitleTracks: 1), (
      audio: false,
      subtitles: false,
    ));
    expect(trackChoices(audioTracks: 1, subtitleTracks: 0), (
      audio: false,
      subtitles: false,
    ));
  });

  test('two or more tracks offer a choice', () {
    expect(trackChoices(audioTracks: 2, subtitleTracks: 3), (
      audio: true,
      subtitles: true,
    ));
  });
}
