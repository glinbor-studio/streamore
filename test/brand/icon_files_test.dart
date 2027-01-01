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

/// Sizes Windows picks for the taskbar, title bar, Start and Alt+Tab.
const _windowsSizes = [16, 24, 32, 48, 256];

/// Side and bytes of each image in an .ico file.
Map<int, Uint8List> _icoImages(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  final count = data.getUint16(4, Endian.little);
  return {
    for (var i = 0; i < count; i++)
      (bytes[6 + i * 16] == 0 ? 256 : bytes[6 + i * 16]): Uint8List.sublistView(
        bytes,
        data.getUint32(6 + i * 16 + 12, Endian.little),
        data.getUint32(6 + i * 16 + 12, Endian.little) +
            data.getUint32(6 + i * 16 + 8, Endian.little),
      ),
  };
}

/// Width and height of a PNG, from its header.
(int, int) _pngSize(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  return (data.getUint32(16), data.getUint32(20));
}

/// Reads the pixel at a fraction of the width and height of an image.
Future<ui.Color Function(double x, double y)> _read(String path) async {
  var bytes = File(path).readAsBytesSync();
  // The largest image of the .ico.
  if (path.endsWith('.ico')) bytes = _icoImages(path)[256]!;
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

  // Without these, Windows draws the 44 px logo on a coloured plate in
  // the taskbar instead of the logo alone.
  for (final size in _windowsSizes) {
    for (final variant in ['', '_altform-unplated']) {
      final path = 'msix/Assets/Square44x44Logo.targetsize-$size$variant.png';
      test('$path is a $size px icon with the colors of the app', () async {
        expect(File(path).existsSync(), isTrue, reason: path);
        expect(_pngSize(File(path).readAsBytesSync()), (size, size));
        if (size >= 32) {
          final pixel = await _read(path);
          expect(pixel(0.35, 0.36), _near(AppColors.accent));
        }
      });
    }
  }

  test('the MSIX carries a resource index, so Windows finds those icons', () {
    // Without resources.pri Windows only looks for the exact file name.
    final pack = File('msix/pack.ps1').readAsStringSync();
    expect(pack, contains('makepri'));
    expect(pack, contains('resources.pri'));
  });

  test('the Windows .ico holds every size Windows asks for', () {
    final images = _icoImages('windows/runner/resources/app_icon.ico');
    expect(images.keys, containsAll(_windowsSizes));
    for (final MapEntry(key: size, value: png) in images.entries) {
      expect(_pngSize(png), (size, size), reason: '$size px image');
    }
  });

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
