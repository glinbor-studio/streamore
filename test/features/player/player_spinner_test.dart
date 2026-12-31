import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:streamora/features/player/presentation/player_spinner.dart';
import 'package:streamora/features/player/presentation/video_controls_theme.dart';

void main() {
  testWidgets('one spinner lasts from the start to the end of the buffering', (
    tester,
  ) async {
    final starting = ValueNotifier(true);
    final buffering = ValueNotifier(false);
    addTearDown(starting.dispose);
    addTearDown(buffering.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PlayerSpinner(starting: starting, buffering: buffering),
      ),
    );
    final spinner = find.byType(CircularProgressIndicator);
    final first = tester.element(spinner);
    expect(
      tester.widget<CircularProgressIndicator>(spinner).color,
      Colors.white,
    );

    buffering.value = true;
    await tester.pump();
    starting.value = false;
    await tester.pump();
    // The same element: the animation goes on instead of starting again.
    expect(tester.element(spinner), same(first));

    buffering.value = false;
    await tester.pump();
    expect(spinner, findsNothing);

    buffering.value = true;
    await tester.pump();
    expect(spinner, findsOneWidget);
  });

  testWidgets('the mobile controls add no spinner of their own', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: mobileVideoControlsTheme(
          Builder(
            builder: (context) =>
                MaterialVideoControlsTheme.of(context)
                    .normal
                    .bufferingIndicatorBuilder!(context),
          ),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
