// Shared harness for the screenshot suites: fonts, PNG capture and a
// stand-in video. See .github/workflows/screenshots.yml.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:clock/clock.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';

/// Where PNGs go; null skips every screenshot suite.
final String? screenshotsDir = Platform.environment['SCREENSHOTS_DIR'];

/// Boundary captured to PNG.
final GlobalKey screenshotBoundary = GlobalKey();

/// Renders with the clock stopped at the same time, so the live progress and
/// the guide look the same in every run.
void testScreenshots(
  String description,
  Future<void> Function(WidgetTester tester) body,
) => testWidgets(
  description,
  (tester) =>
      withClock(Clock.fixed(DateTime(2026, 1, 14, 20, 10)), () => body(tester)),
);

Directory _fontsDir() {
  // .../flutter/bin/cache/dart-sdk/bin/dart -> .../flutter
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    final candidate = Directory('${dir.path}/cache/artifacts/material_fonts');
    if (candidate.existsSync()) return candidate;
    dir = dir.parent;
  }
  final root = Platform.environment['FLUTTER_ROOT'];
  return Directory('$root/bin/cache/artifacts/material_fonts');
}

/// Loads Archivo, Roboto and MaterialIcons so text and icons render for real.
Future<void> loadScreenshotFonts(WidgetTester tester) async {
  final files = _fontsDir().listSync().whereType<File>().toList();
  File find(String name) =>
      files.firstWhere((f) => f.uri.pathSegments.last.toLowerCase() == name);

  Future<void> load(String family, List<String> names) async {
    final loader = FontLoader(family);
    for (final n in names) {
      final bytes = find(n).readAsBytesSync();
      loader.addFont(Future.syncValue(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await tester.runAsync(() async {
    await load('Roboto', [
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf',
      'roboto-black.ttf',
    ]);
    final archivo = FontLoader('Archivo');
    for (final weight in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
    ]) {
      final bytes = File('assets/fonts/Archivo-$weight.ttf').readAsBytesSync();
      archivo.addFont(Future.syncValue(ByteData.sublistView(bytes)));
    }
    await archivo.load();
    await load('MaterialIcons', ['materialicons-regular.otf']);
  });
}

/// Writes the boundary to `<dir>/<name>.png` (the CI screenshots dir
/// by default; the Store suite passes its own).
Future<void> captureScreenshot(
  WidgetTester tester,
  String name,
  double dpr, {
  String? dir,
}) async {
  await tester.runAsync(() async {
    final boundary =
        screenshotBoundary.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: dpr);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('${dir ?? screenshotsDir}/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// Settles, then captures [name].
Future<void> shotScreenshot(
  WidgetTester tester,
  String name,
  double dpr, {
  String? dir,
}) async {
  await tester.pumpAndSettle();
  await captureScreenshot(tester, name, dpr, dir: dir);
}

/// Stand-in for the playing video, under [overlay].
Widget fakeVideo(Widget overlay, {bool showPlayIcon = true}) => RepaintBoundary(
  key: screenshotBoundary,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.dark(),
    home: Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF2A6F8F), Color(0xFF14204A)],
              ),
            ),
          ),
          if (showPlayIcon)
            const Center(
              child: Icon(Icons.play_arrow, size: 96, color: Colors.white54),
            ),
          overlay,
        ],
      ),
    ),
  ),
);
