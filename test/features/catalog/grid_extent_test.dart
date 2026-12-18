import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/shared/widgets/layout.dart';

void main() {
  test('poster columns keep their size on normal windows', () {
    expect(posterGridExtent(360), 170);
    expect(posterGridExtent(900), 170);
  });

  test('poster columns grow with the window up to a cap', () {
    expect(posterGridExtent(1280), greaterThan(170));
    expect(posterGridExtent(1920), greaterThan(posterGridExtent(1280)));
    expect(posterGridExtent(3840), 260);
    expect(posterGridExtent(7680), 260);
  });

  test('channel columns keep their size, grow with the window and cap', () {
    expect(channelGridExtent(360), 220);
    expect(channelGridExtent(1920), greaterThan(220));
    expect(channelGridExtent(7680), 320);
  });
}
