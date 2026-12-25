import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/player/domain/picture_in_picture.dart';
import 'package:streamora/features/player/presentation/picture_in_picture.dart';

void main() {
  group('pipAspectRatio', () {
    test('uses the video size when it is inside the Android range', () {
      expect(pipAspectRatio(width: 1920, height: 1080), closeTo(16 / 9, 1e-9));
      expect(pipAspectRatio(width: 720, height: 1280), closeTo(9 / 16, 1e-9));
    });

    test('defaults to 16:9 while the size is unknown', () {
      expect(pipAspectRatio(), closeTo(16 / 9, 1e-9));
      expect(pipAspectRatio(width: 0, height: 1080), closeTo(16 / 9, 1e-9));
      expect(pipAspectRatio(width: 1920), closeTo(16 / 9, 1e-9));
    });

    test('clamps ratios Android would reject', () {
      // Android only accepts aspect ratios between 1:2.39 and 2.39:1.
      expect(pipAspectRatio(width: 3840, height: 800), closeTo(2.39, 1e-9));
      expect(pipAspectRatio(width: 400, height: 1600), closeTo(1 / 2.39, 1e-9));
    });
  });

  group('playerBackAction', () {
    test('back floats the video while it plays on Android', () {
      expect(
        playerBackAction(isAndroid: true, isPlaying: true),
        PlayerBackAction.pictureInPicture,
      );
    });

    test('back leaves the player when paused or not on Android', () {
      expect(
        playerBackAction(isAndroid: true, isPlaying: false),
        PlayerBackAction.exit,
      );
      expect(
        playerBackAction(isAndroid: false, isPlaying: true),
        PlayerBackAction.exit,
      );
    });
  });

  group('PictureInPictureChannel', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    const channel = MethodChannel('dev.streamora.streamora/picture_in_picture');
    final calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return call.method == 'enter' || call.method == 'isTelevision'
                ? true
                : null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('enter asks Android for the floating window', () async {
      const pip = PictureInPictureChannel();
      expect(
        await pip.enter(
          aspectRatio: 16 / 9,
          playing: true,
          hasPrevious: true,
          hasNext: true,
        ),
        isTrue,
      );
      expect(calls.single.method, 'enter');
      expect(calls.single.arguments, {
        'aspectRatio': 16 / 9,
        'playing': true,
        'hasPrevious': true,
        'hasNext': true,
      });
    });

    test('setAutoEnter arms and disarms leaving the app', () async {
      const pip = PictureInPictureChannel();
      await pip.setAutoEnter(enabled: true, aspectRatio: 4 / 3);
      await pip.setAutoEnter(enabled: false, aspectRatio: 4 / 3);
      expect(calls.map((c) => c.arguments), [
        {'enabled': true, 'aspectRatio': 4 / 3},
        {'enabled': false, 'aspectRatio': 4 / 3},
      ]);
    });

    test('setPlaying keeps the centred button in step', () async {
      const pip = PictureInPictureChannel();
      await pip.setPlaying(
        playing: true,
        aspectRatio: 4 / 3,
        hasPrevious: true,
      );
      await pip.setPlaying(playing: false, aspectRatio: 4 / 3);
      expect(calls.map((c) => c.method), ['setPlaying', 'setPlaying']);
      expect(calls.map((c) => c.arguments), [
        {
          'playing': true,
          'aspectRatio': 4 / 3,
          'hasPrevious': true,
          'hasNext': false,
          'title': null,
          'subtitle': null,
        },
        {
          'playing': false,
          'aspectRatio': 4 / 3,
          'hasPrevious': false,
          'hasNext': false,
          'title': null,
          'subtitle': null,
        },
      ]);
    });

    test('isTelevision asks Android for the device type', () async {
      const pip = PictureInPictureChannel();
      expect(await pip.isTelevision(), isTrue);
      expect(calls.single.method, 'isTelevision');
    });

    test('the centred button tap reaches the player', () async {
      const pip = PictureInPictureChannel();
      var taps = 0;
      final modes = <bool>[];
      pip.setHandlers(
        onModeChanged: modes.add,
        onPlayPause: () => taps++,
        onPrevious: () => taps += 10,
        onNext: () => taps += 100,
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      Future<void> send(String method, Object? arguments) =>
          messenger.handlePlatformMessage(
            channel.name,
            const StandardMethodCodec().encodeMethodCall(
              MethodCall(method, arguments),
            ),
            (_) {},
          );
      await send('playPause', null);
      await send('previous', null);
      await send('next', null);
      await send('modeChanged', true);
      expect(taps, 111);
      expect(modes, [true]);
      pip.setHandlers();
    });

    test(
      'a device without PiP reports not available instead of throwing',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
        const pip = PictureInPictureChannel();
        expect(await pip.enter(aspectRatio: 16 / 9, playing: false), isFalse);
        await pip.setAutoEnter(enabled: true, aspectRatio: 16 / 9);
        await pip.setPlaying(playing: true, aspectRatio: 16 / 9);
      },
    );
  });
}
