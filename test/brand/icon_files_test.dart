import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/shared/theme/app_theme.dart';

const _res = 'android/app/src/main/res';

/// Every committed copy of the square icon.
final List<String> _icons = [
  'assets/brand/icon-1024.png',
  'assets/brand/icon-foreground-1024.png',
  'docs/brand/logo.png',
  for (final density in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) ...[
    '$_res/mipmap-$density/ic_launcher.png',
    '$_res/drawable-$density/ic_launcher_foreground.png',
  ],
  'msix/Assets/Square44x44Logo.png',
  'msix/Assets/Square150x150Logo.png',
  'msix/Assets/Square310x310Logo.png',
  'msix/Assets/StoreLogo.png',
  'windows/runner/resources/app_icon.ico',
];

/// Reads the pixel at a fraction of the width and height of an image.
Future<ui.Color Function(double x, double y)> _read(String path) async {
  var bytes = File(path).readAsBytesSync();
  // The .ico holds a single PNG after its 22 bytes of header.
  if (path.endsWith('.ico')) bytes = Uint8List.sublistView(bytes, 22);
  final codec = await ui.instantiateImageCodec(bytes);
  final image = (await codec.getNextFrame()).image;
  final data = (await image.toByteData())!;
  ui.Color pixel(double x, double y) {
    final column = (x * image.width).floor();
    final row = (y * image.height).floor();
    final at = (row * image.width + column) * 4;
    return ui.Color.fromARGB(
      data.getUint8(at + 3),
      data.getUint8(at),
      data.getUint8(at + 1),
      data.getUint8(at + 2),
    );
  }

  return pixel;
}

/// Matches a color with some room for the resizing of small icons.
Matcher _near(ui.Color expected) => predicate<ui.Color>(
  (color) =>
      (color.r - expected.r).abs() < 0.04 &&
      (color.g - expected.g).abs() < 0.04 &&
      (color.b - expected.b).abs() < 0.04,
  'close to $expected',
);

/// Matches a gray or black without the blue tint of the old brand.
final Matcher _neutral = predicate<ui.Color>(
  (color) => color.a > 0.9 && (color.b - color.r).abs() < 0.06,
  'an opaque neutral color',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final path in _icons) {
    test('$path has the colors of the app', () async {
      final pixel = await _read(path);
      expect(pixel(0.35, 0.36), _near(AppColors.accent));
      if (!path.contains('foreground')) {
        expect(pixel(0.5, 0.05), _neutral);
        expect(pixel(0.9, 0.9), _near(AppColors.background));
      }
    });
  }

  for (final name in ['Wide310x150Logo', 'SplashScreen']) {
    test('$name has the background of the app', () async {
      final pixel = await _read('msix/Assets/$name.png');
      expect(pixel(0, 0), AppColors.background);
    });
  }

  test('the TV banner has the colors of the app', () {
    final banner = File('$_res/drawable/tv_banner.xml').readAsStringSync();
    String hex(ui.Color color) =>
        '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
    final colors = {
      for (final match in RegExp('#[0-9A-F]{6}').allMatches(banner)) match[0],
    };
    expect(colors, {
      '#3A3A42',
      hex(AppColors.background),
      hex(AppColors.accent),
      hex(AppColors.text),
      hex(AppColors.textMuted),
    });
  });
}
