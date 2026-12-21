// Renders the real app screens with the demo catalog to PNG files.
//
// Skipped unless SCREENSHOTS_DIR is set (see .github/workflows/screenshots.yml).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/data/prefs_channel_prefs_repository.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/library/data/prefs_library_repository.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/presentation/playback_error_banner.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/features/player/presentation/video_controls_theme.dart';
import 'package:streamora/main.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/layout.dart';

import '../features/auth/fakes.dart';

final String? _outDir = Platform.environment['SCREENSHOTS_DIR'];
final GlobalKey _boundary = GlobalKey();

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

Future<void> _loadFonts(WidgetTester tester) async {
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
    await load('MaterialIcons', ['materialicons-regular.otf']);
  });
}

String _seededProgress() => jsonEncode([
  {
    'key': 'movie:2',
    'kind': 'movie',
    'id': 2,
    'title': 'Sintel',
    'subtitle': null,
    'seriesId': null,
    'positionMs': 360000,
    'durationMs': 900000,
    'updatedAtMs': 2,
  },
  {
    'key': 'movie:3',
    'kind': 'movie',
    'id': 3,
    'title': 'Elephants Dream',
    'subtitle': null,
    'seriesId': null,
    'positionMs': 150000,
    'durationMs': 660000,
    'updatedAtMs': 1,
  },
]);

/// Recent channels from the demo catalog, so the live screen renders its
/// «Vistos hace poco» row (and the remove button on its cards).
String _seededChannelPrefs() => jsonEncode({
  'favorites': <int>[],
  'recent': [104, 100, 108, 112],
});

Future<void> _pump(
  WidgetTester tester,
  Size size,
  double dpr, {
  PrefsLibraryRepository? library,
}) async {
  tester.view
    ..physicalSize = size * dpr
    ..devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (library != null)
          libraryRepositoryProvider.overrideWithValue(library),
        channelPrefsRepositoryProvider.overrideWithValue(
          PrefsChannelPrefsRepository(
            reader: () => Future.syncValue(_seededChannelPrefs()),
            writer: (_) => Future.value(),
          ),
        ),
        progressRepositoryProvider.overrideWithValue(
          PrefsProgressRepository(
            reader: () => Future.syncValue(_seededProgress()),
            writer: (_) => Future.value(),
          ),
        ),
        authRepositoryProvider.overrideWithValue(
          XtreamAuthRepository(
            store: FakeCredentialStore(),
            checker: (_) async {},
          ),
        ),
        catalogRepositoryProvider.overrideWithValue(
          DemoCatalogRepository(
            () => Future.syncValue(
              File('assets/demo/demo.json').readAsStringSync(),
            ),
          ),
        ),
      ],
      child: RepaintBoundary(key: _boundary, child: const StreamoraApp()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _shot(WidgetTester tester, String name, double dpr) async {
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: dpr);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_outDir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Future<void> _scrollDown(WidgetTester tester, double dy) async {
  await tester.drag(
    find.byType(CustomScrollView).hitTestable().first,
    Offset(0, -dy),
  );
  await tester.pumpAndSettle();
}

void _suite(String platform, Size size, double dpr) {
  testWidgets('$platform screenshots', (tester) async {
    await _loadFonts(tester);
    await _pump(tester, size, dpr);
    await _shot(tester, '$platform-1-login', dpr);

    await tester.tap(find.byKey(const Key('demo')));
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-2-movies', dpr);

    // The section opens straight on its rows, with no banner on top.
    expect(find.byType(HeroBanner), findsNothing);
    await tester.tap(
      find
          .byWidgetPredicate((w) => w is PosterCard && w.progress == null)
          .hitTestable()
          .first,
    );
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-3-movie-detail', dpr);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    await _scrollDown(tester, size.height * 0.8);
    await _shot(tester, '$platform-4-movies-grid', dpr);

    await tester.tap(find.byKey(const Key('nav-series')));
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-5-series', dpr);

    await tester.tap(find.byKey(const Key('nav-live')));
    await tester.pumpAndSettle();
    expect(find.text('Vistos hace poco'), findsOneWidget);
    await _shot(tester, '$platform-6-live', dpr);
  });
}

/// Kind of control that holds the keyboard focus, or null when unknown.
String? _focusedKind() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  String? kind;
  context.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is PosterCard) {
      kind = 'poster';
    } else if (widget is ChoiceChip) {
      kind = 'chip';
    } else if (widget is FilledButton) {
      kind = 'play';
    } else if (widget is OutlinedButton) {
      kind = 'list';
    } else if (widget.key.toString().contains('nav-')) {
      kind = 'nav';
    }
    return kind == null;
  });
  return kind;
}

/// Tabs through the screen and saves the first time each kind of control
/// is focused, so the focus ring can be compared across versions.
Future<void> _tabShots(
  WidgetTester tester,
  String prefix,
  Set<String> kinds,
) async {
  final seen = <String>{};
  for (var i = 0; i < 40 && seen.length < kinds.length; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    final kind = _focusedKind();
    if (kind != null && kinds.contains(kind) && seen.add(kind)) {
      await _shot(tester, '$prefix-$kind', 1);
    }
  }
}

void _focusSuite() {
  testWidgets('windows focus screenshots', (tester) async {
    await _loadFonts(tester);
    await _pump(tester, const Size(1280, 800), 1);
    await tester.tap(find.byKey(const Key('demo')));
    await tester.pumpAndSettle();
    await _tabShots(tester, 'windows-7-focus', {'nav', 'chip', 'poster'});

    await tester.tap(
      find
          .byWidgetPredicate((w) => w is PosterCard && w.progress == null)
          .hitTestable()
          .first,
    );
    await tester.pumpAndSettle();
    await _tabShots(tester, 'windows-8-focus-detail', {'play', 'list'});
  });
}

/// Stand-in for the playing video, with the back button the player keeps in
/// the top-left corner, under [overlay].
Widget _fakeVideo(Widget overlay) => RepaintBoundary(
  key: _boundary,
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
          const Center(
            child: Icon(Icons.play_arrow, size: 96, color: Colors.white54),
          ),
          const SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.arrow_back, color: Colors.white),
              ),
            ),
          ),
          overlay,
        ],
      ),
    ),
  ),
);

/// The error overlay before the banner (a black screen) and after it.
void _playerErrorSuite(String platform, Size size, double dpr) {
  testWidgets('$platform player error screenshots', (tester) async {
    await _loadFonts(tester);
    tester.view
      ..physicalSize = size * dpr
      ..devicePixelRatio = dpr;
    addTearDown(tester.view.reset);

    Future<void> show(String name, Widget overlay) async {
      await tester.pumpWidget(_fakeVideo(overlay));
      await _shot(tester, '$platform-9-player-error-$name', dpr);
    }

    await show(
      'before',
      ColoredBox(
        color: Colors.black,
        child: ErrorView(
          message: 'No se pudo reproducir esta emisión.',
          onRetry: () {},
        ),
      ),
    );
    await show(
      'after',
      PlaybackErrorBanner(
        message: 'Se perdió la conexión con el proveedor.',
        onRetry: () {},
        onBack: () {},
      ),
    );
  });
}

/// An unwatched episode card, hidden and (when it can be) revealed.
void _episodeSuite(String platform, Size size, double dpr) {
  testWidgets('$platform episode synopsis screenshots', (tester) async {
    await _loadFonts(tester);
    tester.view
      ..physicalSize = size * dpr
      ..devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: EpisodeCard(
                  number: 3,
                  title: 'Sintel and the dragon',
                  duration: '24 min',
                  plot:
                      'Sintel finds the dragon she has been searching for '
                      'across the mountains and learns what it cost her. '
                      'Back in the village, nobody believes her story, and '
                      'she must decide whether to go back for the answer.',
                  onToggleWatched: () {},
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await _shot(tester, '$platform-10-episode-hidden', dpr);
    final reveal = find.byKey(const Key('episode-reveal-3'));
    if (reveal.evaluate().isNotEmpty) {
      await tester.tap(reveal);
      await _shot(tester, '$platform-10-episode-revealed', dpr);
    }
  });
}

/// The desktop navigation rail at an extended and a narrow window width.
void _railSuite() {
  for (final size in const [Size(1280, 800), Size(700, 800)]) {
    testWidgets('rail screenshots at ${size.width.toInt()} px', (tester) async {
      await _loadFonts(tester);
      await _pump(tester, size, 1);
      await tester.tap(find.byKey(const Key('demo')));
      await tester.pumpAndSettle();
      await _shot(tester, 'windows-11-rail-${size.width.toInt()}', 1);
    });
  }
}

/// The movie grid on a wide monitor, and a poster under the mouse.
void _gridSuite() {
  testWidgets('wide grid and hover screenshots', (tester) async {
    await _loadFonts(tester);
    await _pump(tester, const Size(1920, 1080), 1);
    await tester.tap(find.byKey(const Key('demo')));
    await tester.pumpAndSettle();
    await _scrollDown(tester, 500);
    await _shot(tester, 'windows-12-grid-1920', 1);

    final poster = find.byType(PosterCard).hitTestable().at(2);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(poster));
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, 'windows-12-hover', 1);
  });
}

String _seededLibrary({required bool withItems}) => jsonEncode({
  'folders': [
    {'id': 'custom-1', 'name': 'Blender'},
    {'id': 'custom-2', 'name': 'Para el finde'},
  ],
  'items': withItems
      ? [
          for (final (i, id) in [1, 2, 3].indexed)
            {
              'key': 'movie:$id',
              'kind': 'movie',
              'id': id,
              'folderId': 'custom-1',
              'addedAtMs': 10 + i,
            },
          for (final (i, id) in [10, 11, 12, 13, 14, 15].indexed)
            {
              'key': 'movie:$id',
              'kind': 'movie',
              'id': id,
              'folderId': 'movies',
              'addedAtMs': 100 + i,
            },
          for (final (i, id) in [500, 501].indexed)
            {
              'key': 'series:$id',
              'kind': 'series',
              'id': id,
              'folderId': 'series',
              'addedAtMs': 200 + i,
            },
        ]
      : <Object>[],
  'sorts': {'custom-1': 'yearAsc'},
});

/// The library: folder list, a folder ordered by year, menus and empty.
void _librarySuite(String platform, Size size, double dpr) {
  Future<void> openLibrary(
    WidgetTester tester, {
    required bool withItems,
  }) async {
    await _loadFonts(tester);
    await _pump(
      tester,
      size,
      dpr,
      library: PrefsLibraryRepository(
        reader: () => Future.syncValue(_seededLibrary(withItems: withItems)),
        writer: (_) => Future.value(),
      ),
    );
    await tester.tap(find.byKey(const Key('demo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav-library')));
    await tester.pumpAndSettle();
  }

  testWidgets('$platform library screenshots', (tester) async {
    await openLibrary(tester, withItems: true);
    await _shot(tester, '$platform-13-library', dpr);

    await tester.tap(find.byKey(const Key('library-folder-menu-custom-1')));
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-13-library-menu', dpr);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('library-folder-custom-1')));
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-13-library-folder', dpr);

    await tester.tap(find.byKey(const Key('library-sort')));
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-13-library-sort', dpr);
  });

  testWidgets('$platform library dialog screenshots', (tester) async {
    await openLibrary(tester, withItems: true);

    await tester.tap(find.byKey(const Key('library-new-folder')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('library-folder-name')),
      'películas',
    );
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-13-library-name-dialog', dpr);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('library-folder-menu-custom-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('library-folder-delete')));
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-13-library-delete-dialog', dpr);
  });

  testWidgets('$platform library empty screenshot', (tester) async {
    await openLibrary(tester, withItems: false);
    await _shot(tester, '$platform-13-library-empty', dpr);
  });
}

/// The mobile player's bottom controls over a fake video, in landscape
/// as on a phone. The bar comes from the real controls theme, so on
/// Android it ends with the picture-in-picture button; the floating
/// window itself is the Android system window and cannot be rendered
/// here, only checked on a device.
void _playerControlsSuite() {
  testWidgets('android player controls screenshot', (tester) async {
    await _loadFonts(tester);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view
      ..physicalSize = const Size(892, 412) * 2.625
      ..devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _fakeVideo(
        mobileVideoControlsTheme(
          Builder(
            builder: (context) {
              final bar = MaterialVideoControlsTheme.of(context)
                  .normal
                  .bottomButtonBar;
              return SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: 16,
                      right: 8,
                      bottom: 24,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const LinearProgressIndicator(
                          value: 0.35,
                          minHeight: 4,
                          backgroundColor: Colors.white24,
                        ),
                        Row(children: bar),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          bottomButtonBar: [
            const Text(
              '12:34 / 45:00',
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
            const Spacer(),
            MaterialCustomButton(
              icon: const Icon(Icons.subtitles_outlined),
              onPressed: () {},
            ),
            MaterialCustomButton(
              icon: const Icon(Icons.audiotrack_outlined),
              onPressed: () {},
            ),
            MaterialCustomButton(
              icon: const Icon(Icons.aspect_ratio),
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
    await _shot(tester, 'android-14-player-controls', 2.625);
  });
}

void main() {
  if (_outDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  _focusSuite();
  _railSuite();
  _gridSuite();
  _librarySuite('windows', const Size(1280, 800), 1);
  _librarySuite('android', const Size(412, 892), 2.625);
  _playerErrorSuite('windows', const Size(1280, 800), 1);
  _playerErrorSuite('android', const Size(412, 892), 2.625);
  _episodeSuite('windows', const Size(720, 300), 1);
  _episodeSuite('android', const Size(412, 420), 2.625);
  _suite('windows', const Size(1280, 800), 1);
  _suite('android', const Size(412, 892), 2.625);
  _playerControlsSuite();
}
