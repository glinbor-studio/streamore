import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'screenshot_harness.dart';

void main() {
  testScreenshots('app icon', (tester) async {
    late ui.Image icon;
    await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(
        File('assets/brand/icon-1024.png').readAsBytesSync(),
      );
      icon = (await codec.getNextFrame()).image;
    });
    tester.view
      ..physicalSize = const Size(900, 300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget sample(Color background, List<double> sizes) => Expanded(
      child: ColoredBox(
        color: background,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 20,
          children: [
            for (final size in sizes)
              SizedBox.square(
                dimension: size,
                child: RawImage(image: icon),
              ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: screenshotBoundary,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              sample(const Color(0xFFD9DEE5), [192]),
              sample(const Color(0xFF000000), [192]),
              sample(const Color(0xFF24262B), [96, 48, 24]),
            ],
          ),
        ),
      ),
    );
    await shotScreenshot(tester, 'android-44-app-icon', 1);
  });
}
