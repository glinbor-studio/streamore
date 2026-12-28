import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:streamora/features/player/presentation/playback_start.dart';
import 'package:streamora/features/player/presentation/video_controls_theme.dart';

void main() {
  group('playbackStart', () {
    late Completer<void> firstFrame;
    late StreamController<Duration> positions;
    late bool started;

    setUp(() {
      firstFrame = Completer<void>();
      positions = StreamController<Duration>.broadcast();
      addTearDown(positions.close);
      started = false;
      unawaited(
        playbackStart(
          firstFrame: firstFrame.future,
          positions: positions.stream,
        ).then((_) => started = true),
      );
    });

    test('waits for the first picture', () async {
      positions
        ..add(Duration.zero)
        ..add(const Duration(seconds: 40));
      await pumpEventQueue();
      expect(started, isFalse);
      firstFrame.complete();
      await pumpEventQueue();
      expect(started, isTrue);
    });

    test('a channel with sound only counts once it moves on', () async {
      positions
        ..add(const Duration(seconds: 40))
        ..add(const Duration(seconds: 41));
      await pumpEventQueue();
      expect(started, isFalse);
      positions.add(const Duration(seconds: 42));
      await pumpEventQueue();
      expect(started, isTrue);
    });
  });

  testWidgets('the buffering spinner yields to the starting one', (
    tester,
  ) async {
    final starting = ValueNotifier(true);
    addTearDown(starting.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: mobileVideoControlsTheme(
          Builder(
            builder: (context) =>
                MaterialVideoControlsTheme.of(context)
                    .normal
                    .bufferingIndicatorBuilder!(context),
          ),
          starting: starting,
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    starting.value = false;
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
