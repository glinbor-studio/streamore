import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/player/presentation/desktop_shortcuts.dart';

void main() {
  late List<String> calls;
  late Duration? seekedBy;
  late double? volumeDelta;
  late bool fullscreen;
  late Map<ShortcutActivator, VoidCallback> shortcuts;

  setUp(() {
    calls = <String>[];
    seekedBy = null;
    volumeDelta = null;
    fullscreen = false;
    shortcuts = desktopShortcuts(
      DesktopShortcutActions(
        play: () => calls.add('play'),
        pause: () => calls.add('pause'),
        playOrPause: () => calls.add('playOrPause'),
        seek: (delta) => seekedBy = delta,
        volume: (delta) => volumeDelta = delta,
        toggleFullscreen: () => calls.add('toggleFullscreen'),
        exitFullscreen: () => calls.add('exitFullscreen'),
        isFullscreen: () => fullscreen,
        close: () => calls.add('close'),
        nextEpisode: () => calls.add('next'),
        previousEpisode: () => calls.add('previous'),
      ),
    );
  });

  VoidCallback pressed(LogicalKeyboardKey key) {
    // SingleActivator uses identity equality, so match on the trigger key.
    final action = shortcuts.entries
        .where(
          (entry) =>
              entry.key is SingleActivator &&
              (entry.key as SingleActivator).trigger == key,
        )
        .map((entry) => entry.value)
        .firstOrNull;
    expect(action, isNotNull, reason: 'Missing shortcut for $key');
    return action!;
  }

  test('arrows seek ten seconds and arrows with volume keys change volume', () {
    pressed(LogicalKeyboardKey.arrowLeft).call();
    expect(seekedBy, const Duration(seconds: -10));

    pressed(LogicalKeyboardKey.arrowRight).call();
    expect(seekedBy, const Duration(seconds: 10));

    pressed(LogicalKeyboardKey.arrowUp).call();
    expect(volumeDelta, 5);

    pressed(LogicalKeyboardKey.arrowDown).call();
    expect(volumeDelta, -5);
  });

  test('space toggles playback and N/P change episode', () {
    pressed(LogicalKeyboardKey.space).call();
    expect(calls, ['playOrPause']);

    pressed(LogicalKeyboardKey.keyN).call();
    pressed(LogicalKeyboardKey.keyP).call();
    expect(calls, ['playOrPause', 'next', 'previous']);
  });

  test('F toggles full screen and Escape exits it or closes the player', () {
    pressed(LogicalKeyboardKey.keyF).call();
    expect(calls, ['toggleFullscreen']);

    fullscreen = true;
    pressed(LogicalKeyboardKey.escape).call();
    expect(calls.last, 'exitFullscreen');

    fullscreen = false;
    pressed(LogicalKeyboardKey.escape).call();
    expect(calls.last, 'close');
  });

  test('F11 toggles full screen like F, as in other Windows players', () {
    pressed(LogicalKeyboardKey.f11).call();
    expect(calls, ['toggleFullscreen']);
  });

  test('missing episodes make their shortcuts harmless', () {
    final noEpisodes = desktopShortcuts(
      DesktopShortcutActions(
        play: () {},
        pause: () {},
        playOrPause: () {},
        seek: (_) {},
        volume: (_) {},
        toggleFullscreen: () {},
        exitFullscreen: () {},
        isFullscreen: () => false,
        close: () {},
      ),
    );

    for (final key in [LogicalKeyboardKey.keyN, LogicalKeyboardKey.keyP]) {
      final action = noEpisodes.entries
          .where(
            (entry) =>
                entry.key is SingleActivator &&
                (entry.key as SingleActivator).trigger == key,
          )
          .map((entry) => entry.value)
          .single;
      expect(action, returnsNormally);
    }
  });
}
