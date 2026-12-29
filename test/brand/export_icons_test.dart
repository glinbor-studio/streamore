// Renders the logo to PNG files used to generate the launcher icons.
//
// Skipped unless ICONS_DIR is set (see .github/workflows/screenshots.yml).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/logo.dart';

/// Lit corner of the icon, so it stands out on a black wallpaper.
const _light = ui.Color(0xFF3A3A42);

/// Side of the exported images.
const _size = 1024.0;

final String? _outDir = Platform.environment['ICONS_DIR'];

Future<void> _write(
  String name, {
  required bool symbol,
  required bool background,
  double radius = _size * 0.22,
  double visible = 1,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final margin = _size * (1 - visible) / 2;
  if (background) {
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
        const ui.Rect.fromLTWH(0, 0, _size, _size),
        ui.Radius.circular(radius),
      ),
      ui.Paint()
        ..shader = ui.Gradient.linear(
          ui.Offset(margin, margin),
          ui.Offset(_size - margin, _size - margin),
          [_light, AppColors.background],
        ),
    );
  }
  if (symbol) {
    // Inside the adaptive-icon safe zone, and centred by eye: the drawing
    // of the triangle leans to the right.
    const logoSize = _size * 0.8;
    canvas
      ..save()
      ..translate(_size / 2 - logoSize * 0.53, (_size - logoSize) / 2);
    const LogoPainter(
      AppColors.accent,
      AppColors.background,
    ).paint(canvas, const ui.Size(logoSize, logoSize));
    canvas.restore();
  }
  final image = await recorder.endRecording().toImage(1024, 1024);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File('$_outDir/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  if (_outDir == null) {
    test('icon export skipped (ICONS_DIR not set)', () {}, skip: true);
    return;
  }
  test('exports launcher icons', () async {
    await _write('icon-1024', symbol: true, background: true);
    await _write('icon-foreground-1024', symbol: true, background: false);
    // Android shows the central 72 of the 108 units and cuts its own shape.
    await _write(
      'icon-background-1024',
      symbol: false,
      background: true,
      radius: 0,
      visible: 72 / 108,
    );
  });
}
