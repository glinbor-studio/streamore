// Renders the browsing sections at television size with the remote
// focus visible: banner, Movies and Series posters and details, Live
// rail, search and categories, login, library, downloads and the
// player panels. Separate file so the screenshots
// action can
// render the same walk on the base code for the before side.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/channel_list_panel.dart';
import 'package:streamora/features/player/presentation/epg_guide_panel.dart';
import 'package:streamora/features/player/presentation/track_picker_sheet.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/action_sheet.dart';
import 'package:streamora/shared/widgets/logo.dart';

import 'screenshot_harness.dart';
import 'screenshots_test.dart';

/// The app as a 1080p television shows it.
Future<void> _pumpTv(WidgetTester tester) => pumpScreenshotApp(
  tester,
  const Size(960, 540),
  2,
  extraOverrides: [televisionProvider.overrideWith((ref) => true)],
);

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// Key of the focused tappable: the focus node sits inside it, so
/// walk up to the nearest keyed ancestor.
Object? _focusedKey() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  Object? key;
  void consider(Key? candidate) {
    if (key == null &&
        candidate is ValueKey<String> &&
        candidate != const Key('focus-ring') &&
        candidate != const Key('hover-glow')) {
      key = candidate;
    }
  }

  consider(context.widget.key);
  context.visitAncestorElements((element) {
    consider(element.widget.key);
    return key == null;
  });
  return key;
}

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  testScreenshots('tv live focus screenshots', (tester) async {
    await loadScreenshotFonts(tester);
    await _pumpTv(tester);
    await enterDemoScreenshot(tester);

    // Movies is the first section: right lands on the first poster.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-28-movies-poster-focus', 2);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-27-live-rail-focus', 2);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-27-live-card-focus', 2);

    // Series posters and the detail Play focus.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-29-series-poster-focus', 2);
    // Down to a trending poster: Continue watching would play the
    // episode instead of opening the detail.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-30-series-detail-focus', 2);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await shotScreenshot(tester, 'tv-30-series-season-focus', 2);
  });

  testScreenshots('tv login, library and player options focus', (tester) async {
    await loadScreenshotFonts(tester);
    await _pumpTv(tester);

    // Login opens on «Usar el móvil», in the phone sign-in captures;
    // below it is the source selector, where OK picks M3U.
    await _key(tester, LogicalKeyboardKey.arrowDown);
    if (_focusedKey() != const Key('source-m3u')) {
      await _key(tester, LogicalKeyboardKey.arrowRight);
    }
    expect(_focusedKey(), const Key('source-m3u'));
    await _key(tester, LogicalKeyboardKey.enter);
    await shotScreenshot(tester, 'tv-31-login-m3u-focus', 2);

    // Mi lista: rail down to it, right onto the first folder, menu
    // key opens its options with the first action focused.
    await enterDemoScreenshot(tester);
    await tester.tap(find.byKey(const Key('nav-library')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-32-library-folder-focus', 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-32-library-menu-focus', 2);
  });

  testScreenshots('tv player options focus', (tester) async {
    await loadScreenshotFonts(tester);
    tester.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      fakeVideo(
        Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () => showActionSheet(
                context,
                title: 'Canal demo',
                actions: [
                  SheetAction(
                    icon: Icons.live_tv,
                    key: const Key('player-option-channels'),
                    label: 'Canales',
                    onTap: () {},
                  ),
                  SheetAction(
                    icon: Icons.calendar_view_day_outlined,
                    key: const Key('player-option-guide'),
                    label: 'Guía',
                    onTap: () {},
                  ),
                  SheetAction(
                    icon: Icons.graphic_eq,
                    key: const Key('player-option-audio'),
                    label: 'Audio',
                    onTap: () {},
                  ),
                  SheetAction(
                    icon: Icons.subtitles_outlined,
                    key: const Key('player-option-subtitles'),
                    label: 'Subtítulos',
                    onTap: () {},
                  ),
                  SheetAction(
                    icon: Icons.fit_screen_outlined,
                    key: const Key('player-option-fit'),
                    label: 'Ajustar imagen',
                    onTap: () {},
                  ),
                ],
              ),
              child: const Text('Opciones'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Opciones'));
    await tester.pumpAndSettle();
    // Down and back up: keyboard highlight, first option focused.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-33-player-options-focus', 2);
  });

  testScreenshots('tv banner', (tester) async {
    // The banner is an Android vector drawable, not a widget: render
    // the same artwork (logo, colours and text of
    // tool/generate_tv_banner.py) only when the drawable is in the
    // tree, so the base side has no banner to show.
    final file = File('android/app/src/main/res/drawable/tv_banner.xml');
    if (!file.existsSync()) return;
    final banner = file.readAsStringSync();
    Color color(String attribute, [int index = 0]) {
      final hex = RegExp('android:$attribute="#([0-9A-F]{6})"')
          .allMatches(banner)
          .elementAt(index)[1]!;
      return Color(int.parse('FF$hex', radix: 16));
    }

    await loadScreenshotFonts(tester);
    tester.view
      ..physicalSize = const Size(1280, 720)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: screenshotBoundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          home: Scaffold(
            body: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [color('startColor'), color('endColor')],
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  StreamoraLogo(
                    size: 180,
                    color: color('fillColor'),
                    waveColor: color('strokeColor', 1),
                  ),
                  const SizedBox(width: 44),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Streamore',
                        style: TextStyle(
                          color: color('fillColor', 1),
                          fontSize: 72,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'TV en directo · Películas · Series',
                        style: TextStyle(
                          color: color('fillColor', 10),
                          fontSize: 28,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await shotScreenshot(tester, 'tv-34-tv-banner', 1);
  });

  testScreenshots('tv live search and categories focus', (tester) async {
    await loadScreenshotFonts(tester);
    await _pumpTv(tester);
    await enterDemoScreenshot(tester);

    // Rail up to Live, OK, right into the content and up to the
    // header: right at the text edge lands on Categorías.
    await _key(tester, LogicalKeyboardKey.arrowUp);
    await _key(tester, LogicalKeyboardKey.enter);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    for (
      var i = 0;
      i < 10 && _focusedKey() != const Key('category-picker');
      i++
    ) {
      await _key(tester, LogicalKeyboardKey.arrowUp);
      if (_focusedKey() != const Key('category-picker')) {
        await _key(tester, LogicalKeyboardKey.arrowRight);
      }
    }
    expect(_focusedKey(), const Key('category-picker'));
    await shotScreenshot(tester, 'tv-35-live-search-categories-focus', 2);

    // OK opens the panel; its footer opens «Elegir qué categorías
    // se ven», first switch focused.
    await _key(tester, LogicalKeyboardKey.enter);
    expect(find.byKey(const Key('category-hide')), findsOneWidget);
    await tester.tap(find.byKey(const Key('category-hide')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hide-categories-sheet')), findsOneWidget);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    await shotScreenshot(tester, 'tv-35-live-hide-categories-focus', 2);
  });

  testScreenshots('tv movie detail focus', (tester) async {
    await loadScreenshotFonts(tester);
    await _pumpTv(tester);
    await enterDemoScreenshot(tester);

    // Right onto the first poster, down to a trending one (Continue
    // watching would play instead of opening the detail), OK opens
    // the detail with its play button focused. The demo has this film
    // half watched, so the button offers to resume it.
    await _key(tester, LogicalKeyboardKey.arrowRight);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.enter);
    expect(find.text('Reanudar'), findsOneWidget);
    await shotScreenshot(tester, 'tv-36-movie-detail-focus', 2);
  });

  testScreenshots('tv library title, its menu and downloads focus', (
    tester,
  ) async {
    await loadScreenshotFonts(tester);
    await _pumpTv(tester);
    await enterDemoScreenshot(tester);
    await tester.tap(find.byKey(const Key('nav-library')));
    await tester.pumpAndSettle();

    // Right onto the first folder, OK opens it on its first title;
    // the menu key opens the title options.
    await _key(tester, LogicalKeyboardKey.arrowRight);
    await _key(tester, LogicalKeyboardKey.enter);
    await shotScreenshot(tester, 'tv-37-library-title-focus', 2);
    await _key(tester, LogicalKeyboardKey.contextMenu);
    expect(find.byKey(const Key('library-item-remove')), findsOneWidget);
    await shotScreenshot(tester, 'tv-37-library-title-menu-focus', 2);

    // Back closes the menu and the folder; right walks to Descargas
    // and OK opens it with the back arrow focused.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    for (
      var i = 0;
      i < 8 && _focusedKey() != const Key('library-folder-downloads');
      i++
    ) {
      await _key(tester, LogicalKeyboardKey.arrowRight);
    }
    expect(_focusedKey(), const Key('library-folder-downloads'));
    await _key(tester, LogicalKeyboardKey.enter);
    expect(find.text('Descargas'), findsWidgets);
    expect(_focusedKey(), const Key('library-back'));
    await shotScreenshot(tester, 'tv-41-downloads-focus', 2);
  });

  testScreenshots('tv player channels, guide and tracks focus', (tester) async {
    await loadScreenshotFonts(tester);
    tester.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    const channels = [
      PlaybackTarget(
        kind: PlaybackKind.live,
        id: 104,
        title: 'Nova Deportes 1',
        subtitle: 'Full HD',
        url: 'demo',
      ),
      PlaybackTarget(
        kind: PlaybackKind.live,
        id: 105,
        title: 'Nova Deportes 2',
        subtitle: 'Full HD',
        url: 'demo',
      ),
      PlaybackTarget(
        kind: PlaybackKind.live,
        id: 106,
        title: 'Fútbol Arena',
        subtitle: 'HD',
        url: 'demo',
      ),
      PlaybackTarget(
        kind: PlaybackKind.live,
        id: 100,
        title: 'Aurora Noticias 24',
        subtitle: 'Full HD',
        url: 'demo',
      ),
      PlaybackTarget(
        kind: PlaybackKind.live,
        id: 108,
        title: 'Clásicos del cine',
        subtitle: 'HD',
        url: 'demo',
      ),
    ];
    final now = DateTime(2026, 12, 24, 21, 15);
    EpgProgramme programme(String title, int fromHour, int toHour) =>
        EpgProgramme(
          channelId: 'nova-deportes-1',
          title: title,
          start: DateTime(2026, 12, 24, fromHour),
          end: DateTime(2026, 12, 24, toHour),
          description: 'Descripción de demostración del programa.',
        );
    final schedule = [
      programme('El partido de la jornada', 21, 23),
      programme('Resumen deportivo', 23, 24),
      EpgProgramme(
        channelId: 'nova-deportes-1',
        title: 'Cine de madrugada',
        start: DateTime(2026, 12, 25),
        end: DateTime(2026, 12, 25, 2),
      ),
    ];

    Future<void> openPanel(
      String label,
      Future<void> Function(BuildContext context) open,
      String shot,
    ) async {
      await tester.pumpWidget(
        fakeVideo(
          Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => open(context),
                child: Text(label),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      // Down and back up: keyboard highlight on the current row.
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.arrowUp);
      await shotScreenshot(tester, shot, 2);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    await openPanel(
      'Canales',
      (context) => showChannelList(
        context,
        channels: channels,
        currentId: 104,
        programmes: {104: schedule.first},
        onPick: (_) {},
      ),
      'tv-38-player-channels-focus',
    );
    await openPanel(
      'Guía',
      (context) => showEpgGuide(
        context,
        channelTitle: 'Nova Deportes 1',
        schedule: schedule,
        now: now,
      ),
      'tv-39-player-guide-focus',
    );
    await openPanel(
      'Audio',
      (context) => showTrackPicker(
        context,
        title: 'Audio',
        options: [
          TrackPickerOption(
            label: 'Español · 5.1 · AC3',
            selected: true,
            onSelected: () async {},
          ),
          TrackPickerOption(
            label: 'Inglés · Estéreo · AAC',
            selected: false,
            onSelected: () async {},
          ),
          TrackPickerOption(
            label: 'Francés · Estéreo · AAC',
            selected: false,
            onSelected: () async {},
          ),
        ],
      ),
      'tv-40-player-tracks-focus',
    );
  });
}
