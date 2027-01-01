import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/player/domain/item_switch_guard.dart';

const _end = Duration(minutes: 44, seconds: 50);
const _length = Duration(minutes: 45);

void main() {
  test('progress is trusted before any switch', () {
    expect(ItemSwitchGuard().settled(_end, _length), isTrue);
  });

  test('the last position of the previous episode is not trusted', () {
    final guard = ItemSwitchGuard()..onSwitch(_end, _length);

    // The player still reports where the previous episode ended.
    expect(guard.settled(_end, _length), isFalse);
    expect(guard.settled(_end + const Duration(seconds: 1), _length), isFalse);
  });

  test('the next episode is trusted once it reports its own length', () {
    final guard = ItemSwitchGuard()..onSwitch(_end, _length);

    expect(guard.settled(_end, const Duration(minutes: 47)), isTrue);
  });

  test('the next episode is trusted once it starts from the beginning', () {
    final guard = ItemSwitchGuard()..onSwitch(_end, _length);

    // Same length, but the position went back to the start.
    expect(guard.settled(const Duration(seconds: 12), _length), isTrue);
    // And it stays trusted while that episode plays to its end.
    expect(guard.settled(_end, _length), isTrue);
  });

  test('an unknown length is never trusted right after a switch', () {
    final guard = ItemSwitchGuard()..onSwitch(_end, _length);

    expect(guard.settled(Duration.zero, Duration.zero), isFalse);
  });
}
