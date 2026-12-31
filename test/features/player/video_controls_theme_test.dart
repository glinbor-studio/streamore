import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:streamora/features/player/presentation/video_controls_theme.dart';
import 'package:streamora/shared/theme/app_theme.dart';

void main() {
  testWidgets('mobile seek bar uses the app accent instead of red', (
    tester,
  ) async {
    late MaterialVideoControlsThemeData normal;
    late MaterialVideoControlsThemeData fullscreen;

    await tester.pumpWidget(
      mobileVideoControlsTheme(
        Builder(
          builder: (context) {
            final theme = MaterialVideoControlsTheme.of(context);
            normal = theme.normal;
            fullscreen = theme.fullscreen;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    for (final theme in [normal, fullscreen]) {
      expect(theme.seekBarPositionColor, AppColors.accent);
      expect(theme.seekBarThumbColor, AppColors.accent);
    }
  });

  testWidgets('controls sit on a darker backdrop and lift the subtitles', (
    tester,
  ) async {
    late MaterialVideoControlsTheme theme;
    await tester.pumpWidget(
      mobileVideoControlsTheme(
        Builder(
          builder: (context) {
            theme = MaterialVideoControlsTheme.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    for (final data in [theme.normal, theme.fullscreen]) {
      // media_kit's default is 40% black: white icons got lost on bright video.
      expect(data.backdropColor!.a, greaterThanOrEqualTo(0.6));
      // Without this the subtitles are drawn over the seek bar.
      expect(data.shiftSubtitlesOnControlsVisibilityChange, isTrue);
    }
  });

  testWidgets('live TV hides the seek bar, a movie keeps it', (tester) async {
    Future<MaterialVideoControlsTheme> themeFor({
      required bool displaySeekBar,
    }) async {
      late MaterialVideoControlsTheme theme;
      await tester.pumpWidget(
        mobileVideoControlsTheme(
          displaySeekBar: displaySeekBar,
          Builder(
            builder: (context) {
              theme = MaterialVideoControlsTheme.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return theme;
    }

    final live = await themeFor(displaySeekBar: false);
    expect(live.normal.displaySeekBar, isFalse);
    expect(live.fullscreen.displaySeekBar, isFalse);

    final movie = await themeFor(displaySeekBar: true);
    expect(movie.normal.displaySeekBar, isTrue);
    expect(movie.fullscreen.displaySeekBar, isTrue);
  });

  testWidgets('seek bar and buttons are lifted off the bottom edge', (
    tester,
  ) async {
    late MaterialVideoControlsTheme theme;
    await tester.pumpWidget(
      mobileVideoControlsTheme(
        Builder(
          builder: (context) {
            theme = MaterialVideoControlsTheme.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    for (final data in [theme.normal, theme.fullscreen]) {
      expect(data.seekBarMargin.bottom, greaterThanOrEqualTo(24));
      expect(data.bottomButtonBarMargin.bottom, data.seekBarMargin.bottom);
      expect(data.seekBarContainerHeight, greaterThanOrEqualTo(48));
    }
  });

  group('vertical gestures', () {
    Future<List<MaterialVideoControlsThemeData>> themes(
      WidgetTester tester, {
      void Function(double)? onVolumeChanged,
      void Function(double)? onBrightnessChanged,
    }) async {
      late MaterialVideoControlsTheme theme;
      await tester.pumpWidget(
        mobileVideoControlsTheme(
          Builder(
            builder: (context) {
              theme = MaterialVideoControlsTheme.of(context);
              return const SizedBox.shrink();
            },
          ),
          initialVolume: 0.4,
          initialBrightness: 0.8,
          onVolumeChanged: onVolumeChanged,
          onBrightnessChanged: onBrightnessChanged,
        ),
      );
      return [theme.normal, theme.fullscreen];
    }

    testWidgets('are enabled only while the controls are hidden', (
      tester,
    ) async {
      for (final theme in await themes(
        tester,
        onVolumeChanged: (_) {},
        onBrightnessChanged: (_) {},
      )) {
        expect(theme.volumeGesture, isTrue);
        expect(theme.brightnessGesture, isTrue);
        expect(theme.gesturesEnabledWhileControlsVisible, isFalse);
        expect(theme.initialVolume, 0.4);
        expect(theme.initialBrightness, 0.8);
      }
    });

    testWidgets('forward the new values to the callbacks', (tester) async {
      final volumes = <double>[];
      final brightnesses = <double>[];

      for (final theme in await themes(
        tester,
        onVolumeChanged: volumes.add,
        onBrightnessChanged: brightnesses.add,
      )) {
        theme.onVolumeChanged!(0.3);
        theme.onBrightnessChanged!(0.6);
      }

      expect(volumes, [0.3, 0.3]);
      expect(brightnesses, [0.6, 0.6]);
    });

    testWidgets('stay off without callbacks', (tester) async {
      for (final theme in await themes(tester)) {
        expect(theme.volumeGesture, isFalse);
        expect(theme.brightnessGesture, isFalse);
      }
    });
  });

  testWidgets('button icons are larger than the media_kit default', (
    tester,
  ) async {
    late MaterialVideoControlsTheme theme;
    await tester.pumpWidget(
      mobileVideoControlsTheme(
        Builder(
          builder: (context) {
            theme = MaterialVideoControlsTheme.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    for (final data in [theme.normal, theme.fullscreen]) {
      expect(data.buttonBarButtonSize, greaterThanOrEqualTo(28));
    }
  });

  testWidgets('android bottom bar ends with the PiP button', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: mobileVideoControlsTheme(
          Builder(
            builder: (context) {
              final bar = MaterialVideoControlsTheme.of(context)
                  .normal
                  .bottomButtonBar;
              return Scaffold(body: Row(children: bar));
            },
          ),
          bottomButtonBar: [
            MaterialCustomButton(
              icon: const Icon(Icons.aspect_ratio),
              onPressed: () {},
            ),
          ],
          onPictureInPicture: () => taps++,
        ),
      ),
    );

    expect(find.byIcon(Icons.picture_in_picture_alt), findsOneWidget);
    await tester.tap(find.byIcon(Icons.picture_in_picture_alt));
    expect(taps, 1);
  });

  testWidgets('no PiP button where it cannot open, as on a TV', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    late MaterialVideoControlsTheme theme;
    await tester.pumpWidget(
      mobileVideoControlsTheme(
        Builder(
          builder: (context) {
            theme = MaterialVideoControlsTheme.of(context);
            return const SizedBox.shrink();
          },
        ),
        bottomButtonBar: const [SizedBox.shrink()],
      ),
    );

    expect(theme.normal.bottomButtonBar, hasLength(1));
  });

  testWidgets('no PiP button off Android', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    late MaterialVideoControlsTheme theme;
    await tester.pumpWidget(
      mobileVideoControlsTheme(
        Builder(
          builder: (context) {
            theme = MaterialVideoControlsTheme.of(context);
            return const SizedBox.shrink();
          },
        ),
        bottomButtonBar: const [SizedBox.shrink()],
        onPictureInPicture: () {},
      ),
    );

    expect(theme.normal.bottomButtonBar, hasLength(1));
  });
}
