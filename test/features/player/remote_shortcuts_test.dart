import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/player/presentation/remote_shortcuts.dart';

void main() {
  late List<String> calls;
  late RemotePlayerActions actions;

  setUp(() {
    calls = <String>[];
    actions = RemotePlayerActions(
      play: () => calls.add('play'),
      pause: () => calls.add('pause'),
      playOrPause: () => calls.add('playOrPause'),
      stop: () => calls.add('stop'),
      seek: (delta) => calls.add('seek:${delta.inSeconds}'),
      volume: (delta) => calls.add('volume:$delta'),
      next: () => calls.add('next'),
      previous: () => calls.add('previous'),
      showChannels: () => calls.add('channels'),
      showGuide: () => calls.add('guide'),
      showOptions: () => calls.add('options'),
    );
  });

  Future<void> pumpRemote(
    WidgetTester tester, {
    required bool isLive,
    Widget? child,
    bool enabled = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RemotePlayerShortcuts(
          actions: actions,
          isLive: isLive,
          enabled: enabled,
          child: child ?? const Scaffold(body: SizedBox.expand()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('live remote zaps, opens guide and channels', (tester) async {
    await pumpRemote(tester, isLive: true);

    await key(tester, LogicalKeyboardKey.enter);
    await key(tester, LogicalKeyboardKey.channelUp);
    await key(tester, LogicalKeyboardKey.channelDown);
    await key(tester, LogicalKeyboardKey.arrowRight);
    await key(tester, LogicalKeyboardKey.arrowLeft);
    await key(tester, LogicalKeyboardKey.arrowUp);
    await key(tester, LogicalKeyboardKey.arrowDown);
    await key(tester, LogicalKeyboardKey.contextMenu);
    await key(tester, LogicalKeyboardKey.mediaPlayPause);
    await key(tester, LogicalKeyboardKey.mediaTrackNext);
    await key(tester, LogicalKeyboardKey.mediaTrackPrevious);
    await key(tester, LogicalKeyboardKey.mediaStop);

    expect(calls, [
      'playOrPause',
      'next',
      'previous',
      'next',
      'previous',
      'guide',
      'channels',
      'options',
      'playOrPause',
      'next',
      'previous',
      'stop',
    ]);
  });

  testWidgets('VOD remote seeks and changes volume', (tester) async {
    await pumpRemote(tester, isLive: false);

    await key(tester, LogicalKeyboardKey.select);
    await key(tester, LogicalKeyboardKey.arrowRight);
    await key(tester, LogicalKeyboardKey.arrowLeft);
    await key(tester, LogicalKeyboardKey.arrowUp);
    await key(tester, LogicalKeyboardKey.arrowDown);
    await key(tester, LogicalKeyboardKey.channelUp);
    await key(tester, LogicalKeyboardKey.contextMenu);

    expect(calls, [
      'playOrPause',
      'seek:10',
      'seek:-10',
      'volume:5.0',
      'volume:-5.0',
      'next',
      'options',
    ]);
  });

  testWidgets('focused control keeps OK and arrows', (tester) async {
    await pumpRemote(
      tester,
      isLive: true,
      child: Scaffold(
        body: FilledButton(
          autofocus: true,
          onPressed: () => calls.add('button'),
          child: const Text('Audio'),
        ),
      ),
    );

    Focus.of(tester.element(find.text('Audio'))).requestFocus();
    await tester.pumpAndSettle();
    calls.clear();
    await key(tester, LogicalKeyboardKey.enter);
    expect(calls, ['button']);

    // Channel and media keys still work while a control has focus.
    await key(tester, LogicalKeyboardKey.channelUp);
    expect(calls, ['button', 'next']);
  });

  testWidgets('disabled, the desktop controls keep the keyboard in live TV', (
    tester,
  ) async {
    // Like media_kit's desktop controls: their own shortcuts around an
    // autofocused node. The remote must not take the focus from them.
    await pumpRemote(
      tester,
      isLive: true,
      enabled: false,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyF): () =>
              calls.add('desktop:fullscreen'),
          const SingleActivator(LogicalKeyboardKey.keyN): () =>
              calls.add('desktop:next'),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              calls.add('desktop:volume-down'),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              calls.add('desktop:seek'),
        },
        child: const Focus(
          autofocus: true,
          child: Scaffold(body: SizedBox.expand()),
        ),
      ),
    );

    await key(tester, LogicalKeyboardKey.keyF);
    await key(tester, LogicalKeyboardKey.keyN);
    await key(tester, LogicalKeyboardKey.arrowDown);
    await key(tester, LogicalKeyboardKey.arrowRight);

    expect(calls, [
      'desktop:fullscreen',
      'desktop:next',
      'desktop:volume-down',
      'desktop:seek',
    ]);
  });
}
