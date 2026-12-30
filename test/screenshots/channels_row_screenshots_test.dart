// Renders channels without a logo, and a row that does not fit with the
// mouse over it. Separate file so the screenshots action can render the
// same scene on the base code for the before side.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/layout.dart';

import 'screenshot_harness.dart';

const _channels = [
  'Canal Uno',
  'Canal Dos',
  'Noticias 24',
  'Deportes Norte',
  'Cine Clásico',
  'Infantil',
  'Documentales',
  'Música Total',
  'Cocina',
  'Viajes',
  'Historia',
  'Naturaleza',
];

const _posters = [
  'La isla perdida',
  'Puerto de medianoche',
  'Señal helada',
  'El último tren',
  'Marea baja',
  'Jardín de invierno',
  'Órbita',
  'La frontera',
  'Corazón de acero',
  'Polvo rojo',
  'El archivo',
  'Neón',
];

Future<void> _pump(WidgetTester tester, Widget body, Size size, double dpr) {
  tester.view
    ..physicalSize = size * dpr
    ..devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    RepaintBoundary(
      key: screenshotBoundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        home: Scaffold(body: body),
      ),
    ),
  );
}

Widget _grid({required int columns}) => GridView.count(
  crossAxisCount: columns,
  padding: const EdgeInsets.all(16),
  mainAxisSpacing: 12,
  crossAxisSpacing: 12,
  childAspectRatio: 1.25,
  children: [
    for (final name in _channels)
      ChannelCard(
        title: name,
        programmeLabel: 'Programa en emisión',
        programmeProgress: 0.4,
        onTap: () {},
      ),
  ],
);

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  for (final (platform, size, dpr, columns) in [
    ('android', const Size(412, 892), 2.625, 2),
    ('windows', const Size(1280, 800), 1.0, 5),
    ('tv', const Size(960, 540), 2.0, 5),
  ]) {
    testScreenshots('$platform channels without logo', (tester) async {
      await loadScreenshotFonts(tester);
      await _pump(tester, _grid(columns: columns), size, dpr);
      if (platform == 'tv') {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      }
      await shotScreenshot(tester, '$platform-43-live-channels-no-logo', dpr);
    });
  }

  testScreenshots('windows row under the mouse', (tester) async {
    await loadScreenshotFonts(tester);
    await _pump(
      tester,
      Column(
        children: [
          PosterRow(
            title: 'Tendencias',
            itemCount: _posters.length * 2,
            itemBuilder: (_, i, width) => PosterCard(
              title: _posters[i % _posters.length],
              width: width,
              onTap: () {},
            ),
          ),
        ],
      ),
      const Size(1280, 460),
      1,
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    // Between two posters, so neither lifts.
    Offset gap() =>
        tester.getTopLeft(find.byType(PosterCard).hitTestable().at(3)) +
        const Offset(-6, 100);
    await mouse.moveTo(gap());
    await tester.pump();
    final forward = find.byTooltip('Siguientes');
    if (tester.any(forward)) {
      await tester.tap(forward, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await mouse.moveTo(gap());
    }
    await shotScreenshot(tester, 'windows-43-movies-row-mouse', 1);
  });
}
