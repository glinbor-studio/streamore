import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/player/presentation/media_controls.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dev.streamora.streamora/media_controls');
  const controls = MediaControlsChannel();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<void> press(String button) => messenger.handlePlatformMessage(
    channel.name,
    const StandardMethodCodec().encodeMethodCall(MethodCall(button)),
    (_) {},
  );

  test('tells Windows what plays and which buttons work', () async {
    await controls.update(
      playing: true,
      hasPrevious: false,
      hasNext: true,
      title: 'Capítulo 1',
      subtitle: 'Serie',
    );
    await controls.clear();

    expect(calls.map((call) => call.method), ['update', 'clear']);
    expect(calls.first.arguments, {
      'playing': true,
      'hasPrevious': false,
      'hasNext': true,
      'title': 'Capítulo 1',
      'subtitle': 'Serie',
    });
  });

  test('each button reaches its own action until the player closes', () async {
    final pressed = <String>[];
    controls.listen(
      onPlay: () => pressed.add('play'),
      onPause: () => pressed.add('pause'),
      onPrevious: () => pressed.add('previous'),
      onNext: () => pressed.add('next'),
    );
    for (final button in ['play', 'pause', 'previous', 'next']) {
      await press(button);
    }
    await controls.clear();
    await press('play');

    expect(pressed, ['play', 'pause', 'previous', 'next']);
  });

  test('playback goes on when Windows has no media controls', () async {
    messenger.setMockMethodCallHandler(channel, null);
    await controls.update(
      playing: true,
      hasPrevious: false,
      hasNext: false,
      title: 'Película',
    );
    await controls.clear();
  });
}
