// Renders the real app screens with the demo catalog to PNG files.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'dart:async';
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
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/downloads_screen.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/app/watched.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/auth_failure.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/data/prefs_channel_prefs_repository.dart';
import 'package:streamora/features/catalog/domain/catalog_repository.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/trending.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/downloads/domain/download_item.dart';
import 'package:streamora/features/library/data/prefs_library_repository.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/data/prefs_watched_repository.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/channel_list_panel.dart';
import 'package:streamora/features/player/presentation/desktop_shortcuts.dart';
import 'package:streamora/features/player/presentation/desktop_video_controls.dart';
import 'package:streamora/features/player/presentation/episode_label.dart';
import 'package:streamora/features/player/presentation/live_badge.dart';
import 'package:streamora/features/player/presentation/playback_error_banner.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/features/player/presentation/video_controls_theme.dart';
import 'package:streamora/main.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/layout.dart';

import '../app/download_fakes.dart';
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
    'updatedAtMs': 3,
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
  {
    'key': 'episode:9002',
    'kind': 'episode',
    'id': 9002,
    'title': 'Señal carmesí',
    'subtitle': 'T1 E3',
    'seriesId': 500,
    'positionMs': 1200000,
    'durationMs': 3000000,
    'updatedAtMs': 2,
  },
]);

/// Sintel already in Mi lista, so its detail shows that state.
String _seededDetailLibrary() => jsonEncode({
  'folders': <Object>[],
  'items': [
    {
      'key': 'movie:2',
      'kind': 'movie',
      'id': 2,
      'folderId': 'movies',
      'addedAtMs': 1,
    },
  ],
  'sorts': <String, Object>{},
});

/// Trending titles matching the demo catalog, no network or token.
class _FakeTrending implements TrendingSource {
  const new({this.gate});

  /// When set, both lists wait for it, to render the skeleton row.
  final Completer<void>? gate;

  @override
  Future<List<TrendingTitle>> movies() async {
    await gate?.future;
    return const [
      TrendingTitle(tmdbId: 1, rank: 0, title: 'Sintel', year: 2010),
      TrendingTitle(tmdbId: 2, rank: 1, title: 'Big Buck Bunny', year: 2008),
      TrendingTitle(tmdbId: 3, rank: 2, title: 'Elephants Dream', year: 2006),
    ];
  }

  @override
  Future<List<TrendingTitle>> series() async {
    await gate?.future;
    return const [
      TrendingTitle(tmdbId: 4, rank: 0, title: 'Señal carmesí', year: 2024),
      TrendingTitle(
        tmdbId: 5,
        rank: 1,
        title: 'Puerto de medianoche',
        year: 2017,
      ),
    ];
  }
}

/// Demo catalog with one section forced to loading, error or empty.
class _StateCatalog extends DemoCatalogRepository {
  new(this.mode, this.section)
    : super(
        () =>
            Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
      );

  /// One of `loading`, `error`, `empty`.
  final String mode;

  /// One of `movies`, `series`, `live`.
  final String section;

  Future<List<T>> _forced<T>(String name, Future<List<T>> Function() real) {
    if (name != section) return real();
    return switch (mode) {
      'loading' => Completer<List<T>>().future,
      'error' => Future<List<T>>.error(Exception('offline')),
      _ => Future.syncValue(<T>[]),
    };
  }

  @override
  Future<List<Movie>> movies() => _forced('movies', super.movies);

  @override
  Future<List<Series>> series() => _forced('series', super.series);

  @override
  Future<List<LiveChannel>> liveChannels() =>
      _forced('live', super.liveChannels);
}

/// Demo catalog plus quality copies of two seeded channels, so the
/// live screenshots show the quality chip on grouped cards.
class _CopiesCatalog extends DemoCatalogRepository {
  new()
    : super(
        () =>
            Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
      );

  @override
  Future<List<LiveChannel>> liveChannels() async => [
    ...await super.liveChannels(),
    LiveChannel(id: 121, title: 'Nova Deportes 1 HD', categoryId: 2),
    LiveChannel(id: 122, title: 'Nova Deportes 1 Full HD', categoryId: 2),
    LiveChannel(id: 123, title: 'Fútbol Arena HD', categoryId: 2),
    LiveChannel(id: 124, title: 'Fútbol Arena Full HD', categoryId: 2),
  ];
}

DemoCatalogRepository _demoCatalog() => _CopiesCatalog();

Future<void> _pump(
  WidgetTester tester,
  Size size,
  double dpr, {
  PrefsLibraryRepository? library,
  CatalogRepository? catalog,
  TrendingSource? trending = const _FakeTrending(),
  Future<void> Function(Credentials)? checker,
  bool settle = true,
}) async {
  tester.view
    ..physicalSize = size * dpr
    ..devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  final downloads = FakeDownloads();
  await downloads.manager.init();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        libraryRepositoryProvider.overrideWithValue(
          library ??
              PrefsLibraryRepository(
                reader: () => Future.syncValue(_seededDetailLibrary()),
                writer: (_) => Future.value(),
              ),
        ),
        progressRepositoryProvider.overrideWithValue(
          PrefsProgressRepository(
            reader: () => Future.syncValue(_seededProgress()),
            writer: (_) => Future.value(),
          ),
        ),
        watchedRepositoryProvider.overrideWithValue(
          PrefsWatchedRepository(
            reader: () =>
                Future.syncValue(jsonEncode(['episode:9000', 'episode:9001'])),
            writer: (_) => Future.value(),
          ),
        ),
        channelPrefsRepositoryProvider.overrideWithValue(
          PrefsChannelPrefsRepository(
            reader: () => Future.syncValue(
              jsonEncode({
                'favorites': [104, 108, 118],
                'recent': [106, 100, 112],
              }),
            ),
            writer: (_) => Future.value(),
          ),
        ),
        trendingSourceProvider.overrideWithValue(trending),
        downloadManagerProvider.overrideWithValue(downloads.manager),
        authRepositoryProvider.overrideWithValue(
          XtreamAuthRepository(
            store: FakeCredentialStore(),
            checker: checker ?? (_) async {},
          ),
        ),
        catalogRepositoryProvider.overrideWithValue(catalog ?? _demoCatalog()),
      ],
      child: RepaintBoundary(key: _boundary, child: const StreamoraApp()),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _capture(WidgetTester tester, String name, double dpr) async {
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

Future<void> _shot(WidgetTester tester, String name, double dpr) async {
  await tester.pumpAndSettle();
  await _capture(tester, name, dpr);
}

/// For loading states whose shimmer never settles.
Future<void> _shotUnsettled(
  WidgetTester tester,
  String name,
  double dpr,
) async {
  await tester.pump(const Duration(milliseconds: 300));
  await _capture(tester, name, dpr);
}

Future<void> _scrollDown(WidgetTester tester, double dy) async {
  await tester.drag(
    find.byType(CustomScrollView).hitTestable().first,
    Offset(0, -dy),
  );
  await tester.pumpAndSettle();
}

Future<void> _enterDemo(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('demo')));
  await tester.pumpAndSettle();
}

void _suite(String platform, Size size, double dpr) {
  testWidgets('$platform screenshots', (tester) async {
    await _loadFonts(tester);
    await _pump(tester, size, dpr);
    await _shot(tester, '$platform-1-login', dpr);

    await _enterDemo(tester);
    await _shot(tester, '$platform-2-movies', dpr);

    // The section opens straight on its rows, with no banner on top.
    expect(find.byType(HeroBanner), findsNothing);
    // Sintel is seeded in Mi lista and in continue watching.
    final sintel = find
        .byWidgetPredicate(
          (w) => w is PosterCard && w.title == 'Sintel' && w.progress == null,
        )
        .hitTestable();
    await tester.ensureVisible(sintel.first);
    await tester.pumpAndSettle();
    await tester.tap(sintel.first);
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-3-movie-detail', dpr);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    await _scrollDown(tester, size.height * 0.8);
    await _shot(tester, '$platform-4-movies-grid', dpr);

    await tester.tap(find.byKey(const Key('nav-series')));
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-5-series', dpr);

    // Series detail: two episodes watched, the third in progress.
    await tester.enterText(
      find.byType(TextFormField).hitTestable(),
      'senal carmesi',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PosterCard).hitTestable().first);
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-5-series-detail', dpr);
    await tester.tap(find.byKey(const Key('detail-back')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav-live')));
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-6-live', dpr);
  });
}

/// Search with results, without results, and the category picker.
void _searchSuite(String platform, Size size, double dpr) {
  testWidgets('$platform search screenshots', (tester) async {
    await _loadFonts(tester);
    await _pump(tester, size, dpr);
    await _enterDemo(tester);

    await tester.enterText(find.byType(TextFormField).hitTestable(), 'sintel');
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-14-search-results', dpr);

    await tester.enterText(
      find.byType(TextFormField).hitTestable(),
      'zzzz-no-existe',
    );
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-14-search-empty', dpr);

    await tester.tap(find.byTooltip('Borrar búsqueda'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('category-picker')).hitTestable());
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-14-category-sheet', dpr);
    await tester.ensureVisible(find.byKey(const Key('category-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('category-1')));
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-14-category-grid', dpr);

    await tester.tap(find.byKey(const Key('nav-live')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).hitTestable(),
      'nova deportes',
    );
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-14-live-search', dpr);
  });
}

/// Catalog loading, error and empty for each section, plus the
/// trending skeleton while its source is still answering.
void _catalogStatesSuite(String platform, Size size, double dpr) {
  for (final mode in ['loading', 'error', 'empty']) {
    for (final section in ['movies', 'series', 'live']) {
      testWidgets('$platform catalog $section $mode screenshot', (
        tester,
      ) async {
        await _loadFonts(tester);
        await _pump(
          tester,
          size,
          dpr,
          catalog: _StateCatalog(mode, section),
          trending: null,
          settle: mode != 'loading',
        );
        await tester.tap(find.byKey(const Key('demo')));
        if (mode == 'loading') {
          // Let the demo session land in the shell before navigating;
          // the skeleton shimmer means settle is not an option.
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 300));
          }
        } else {
          await tester.pumpAndSettle();
        }
        if (section != 'movies') {
          await tester.tap(find.byKey(Key('nav-$section')));
          if (mode == 'loading') {
            await tester.pump(const Duration(milliseconds: 300));
          } else {
            await tester.pumpAndSettle();
          }
        }
        if (mode == 'loading') {
          await _shotUnsettled(tester, '$platform-15-$section-$mode', dpr);
          // Dispose the shimmer so no timer is left pending.
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        } else {
          await _shot(tester, '$platform-15-$section-$mode', dpr);
        }
      });
    }
  }

  testWidgets('$platform trending skeleton screenshot', (tester) async {
    await _loadFonts(tester);
    await _pump(
      tester,
      size,
      dpr,
      trending: _FakeTrending(gate: Completer<void>()),
      settle: false,
    );
    await tester.tap(find.byKey(const Key('demo')));
    await tester.pump(const Duration(milliseconds: 600));
    await _shotUnsettled(tester, '$platform-15-trending-skeleton', dpr);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}

/// Login error, sign-out dialog and the undo snackbar.
void _sessionSuite(String platform, Size size, double dpr) {
  testWidgets('$platform login error screenshot', (tester) async {
    await _loadFonts(tester);
    await _pump(
      tester,
      size,
      dpr,
      checker: (_) async =>
          throw const AuthFailure(AuthFailureType.unauthorized),
    );
    await tester.enterText(find.byKey(const Key('server')), 'fake.test');
    await tester.enterText(find.byKey(const Key('username')), 'user');
    await tester.enterText(find.byKey(const Key('password')), 'pass');
    await tester.tap(find.byKey(const Key('login')));
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-16-login-error', dpr);
  });

  testWidgets('$platform sign out and undo screenshots', (tester) async {
    await _loadFonts(tester);
    await _pump(tester, size, dpr);
    await _enterDemo(tester);

    final remove = find.byKey(const Key('continue-remove')).hitTestable();
    await tester.ensureVisible(remove.first);
    await tester.pumpAndSettle();
    await tester.tap(remove.first);
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, '$platform-16-undo-snackbar', dpr);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    final logout = find.byKey(const Key('logout'));
    if (logout.evaluate().isEmpty) {
      await tester.tap(find.byKey(const Key('profile-menu')));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('logout')));
    await tester.pumpAndSettle();
    await _shot(tester, '$platform-16-sign-out-dialog', dpr);
  });
}

/// Downloads: completed, downloading and queued, plus the empty state.
void _downloadsSuite(String platform, Size size, double dpr) {
  Future<void> pumpDownloads(WidgetTester tester, FakeDownloads fake) async {
    tester.view
      ..physicalSize = size * dpr
      ..devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [downloadManagerProvider.overrideWithValue(fake.manager)],
        child: RepaintBoundary(
          key: _boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.dark(),
            home: Scaffold(body: DownloadsScreen(onBack: () {})),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  DownloadItem item(int id, String title) => DownloadItem(
    kind: PlaybackKind.movie,
    id: id,
    title: title,
    extension: 'mp4',
    totalBytes: 10 * 1024 * 1024,
  );

  testWidgets('$platform downloads screenshots', (tester) async {
    await _loadFonts(tester);
    final fake = FakeDownloads();
    await fake.manager.init();
    await pumpDownloads(tester, fake);
    await fake.manager.enqueue(item(1, 'Big Buck Bunny'));
    await tester.pump();
    fake.engine.gates.last.complete();
    await tester.pump();
    await fake.manager.enqueue(item(2, 'Sintel'));
    await tester.pump();
    fake.engine.progress.last(5 * 1024 * 1024, 10 * 1024 * 1024);
    await tester.pump();
    await fake.manager.enqueue(item(3, 'Elephants Dream'));
    await tester.pump();
    await _shot(tester, '$platform-17-downloads', dpr);
  });

  testWidgets('$platform downloads empty screenshot', (tester) async {
    await _loadFonts(tester);
    final fake = FakeDownloads();
    await fake.manager.init();
    await pumpDownloads(tester, fake);
    await _shot(tester, '$platform-17-downloads-empty', dpr);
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
    await _enterDemo(tester);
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
          overlay,
        ],
      ),
    ),
  ),
);

Widget _barIcon(IconData icon) =>
    IconButton(icon: Icon(icon), color: Colors.white, onPressed: () {});

/// Player control bars over the fake video. media_kit's own buttons need
/// a live player, so the desktop bar reuses the real theme bars' custom
/// buttons with static substitutes, and the mobile bar replicates the
/// inline layout with plain widgets.
void _playerControlsSuite() {
  testWidgets('windows player controls screenshot', (tester) async {
    await _loadFonts(tester);
    tester.view
      ..physicalSize = const Size(1280, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = desktopControlsTheme(
      actions: DesktopShortcutActions(
        play: () {},
        pause: () {},
        playOrPause: () {},
        seek: (_) {},
        volume: (_) {},
        toggleFullscreen: () {},
        exitFullscreen: () {},
        isFullscreen: () => false,
        close: () {},
      ),
      isLive: false,
      labels: ValueNotifier(
        const EpisodeLabels(current: 'Sintel', previous: '1', next: '3'),
      ),
      onBack: () {},
      onSubtitles: () {},
      onAudio: () {},
      onToggleFit: () {},
    );
    final custom = theme.bottomButtonBar
        .where((w) => w.key.toString().contains('player-'))
        .toList();
    await tester.pumpWidget(
      _fakeVideo(
        Column(
          children: [
            SafeArea(child: Row(children: theme.topButtonBar)),
            const Spacer(),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: LinearProgressIndicator(value: 0.4),
            ),
            Row(
              children: [
                _barIcon(Icons.skip_previous),
                _barIcon(Icons.pause),
                _barIcon(Icons.skip_next),
                _barIcon(Icons.volume_up),
                const Text(
                  '06:00 / 15:00',
                  style: TextStyle(color: Colors.white),
                ),
                const Spacer(),
                ...custom,
                _barIcon(Icons.fullscreen),
              ],
            ),
          ],
        ),
      ),
    );
    await _shot(tester, 'windows-18-player-controls', 1);
  });

  testWidgets('android player controls screenshot', (tester) async {
    await _loadFonts(tester);
    tester.view
      ..physicalSize = const Size(412, 892) * 2.625
      ..devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _fakeVideo(
        const ColoredBox(
          color: Color(0x99000000),
          child: Column(
            children: [
              SafeArea(
                child: Row(
                  children: [
                    Icon(Icons.arrow_back, color: Colors.white),
                    SizedBox(width: 8),
                    Text(
                      'Nova Deportes 1',
                      style: TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ],
                ),
              ),
              Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.skip_previous, color: Colors.white, size: 40),
                  SizedBox(width: 24),
                  Icon(Icons.pause, color: Colors.white, size: 56),
                  SizedBox(width: 24),
                  Icon(Icons.skip_next, color: Colors.white, size: 40),
                ],
              ),
              Spacer(),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    LiveBadge(),
                    Spacer(),
                    Icon(Icons.subtitles_outlined, color: Colors.white),
                    SizedBox(width: 16),
                    Icon(Icons.audiotrack_outlined, color: Colors.white),
                    SizedBox(width: 16),
                    Icon(Icons.aspect_ratio, color: Colors.white),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: LinearProgressIndicator(value: 0.4),
              ),
            ],
          ),
        ),
      ),
    );
    await _shot(tester, 'android-18-player-controls', 2.625);
  });
}

/// The error overlay before the banner (a black screen) and after it.
void _playerErrorSuite(String platform, Size size, double dpr) {
  testWidgets('$platform player error screenshots', (tester) async {
    await _loadFonts(tester);
    tester.view
      ..physicalSize = size * dpr
      ..devicePixelRatio = dpr;
    addTearDown(tester.view.reset);

    Future<void> show(String name, Widget overlay) async {
      await tester.pumpWidget(
        _fakeVideo(
          Stack(
            fit: StackFit.expand,
            children: [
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
      );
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
      await _enterDemo(tester);
      await _shot(tester, 'windows-11-rail-${size.width.toInt()}', 1);
    });
  }
}

/// The movie grid on a wide monitor, and a poster under the mouse.
void _gridSuite() {
  testWidgets('wide grid and hover screenshots', (tester) async {
    await _loadFonts(tester);
    await _pump(tester, const Size(1920, 1080), 1);
    await _enterDemo(tester);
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
    await _enterDemo(tester);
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
void _pipPlayerControlsSuite() {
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

/// The channel panel docked right over the fake video, as zapping
/// shows it on a landscape phone.
void _channelListSuite() {
  testWidgets('android channel list screenshot', (tester) async {
    await _loadFonts(tester);
    tester.view
      ..physicalSize = const Size(892, 412) * 2.625
      ..devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    PlaybackTarget channel(int id, String title, String quality) =>
        PlaybackTarget(
          kind: PlaybackKind.live,
          id: id,
          title: title,
          subtitle: quality,
          url: 'https://example.invalid/$id',
        );
    await tester.pumpWidget(
      _fakeVideo(
        Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: AppColors.surface,
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(20),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: 420,
              height: double.infinity,
              child: Padding(
                padding: const EdgeInsets.only(top: 20),
                child: ChannelListPanel(
                  channels: [
                    channel(1, 'Nova Deportes 1', 'Full HD'),
                    channel(2, 'Nova Deportes 2', 'HD'),
                    channel(3, 'Fútbol Arena', 'Full HD'),
                    channel(4, 'Cine Clásico', 'Estándar'),
                    channel(5, 'Series 24h', 'HD'),
                  ],
                  currentId: 3,
                  onPick: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await _shot(tester, 'android-19-channel-list', 2.625);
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
  _playerControlsSuite();
  _pipPlayerControlsSuite();
  _channelListSuite();
  _episodeSuite('windows', const Size(720, 300), 1);
  _episodeSuite('android', const Size(412, 420), 2.625);
  _suite('windows', const Size(1280, 800), 1);
  _suite('android', const Size(412, 892), 2.625);
  _searchSuite('windows', const Size(1280, 800), 1);
  _searchSuite('android', const Size(412, 892), 2.625);
  _catalogStatesSuite('windows', const Size(1280, 800), 1);
  _catalogStatesSuite('android', const Size(412, 892), 2.625);
  _sessionSuite('windows', const Size(1280, 800), 1);
  _sessionSuite('android', const Size(412, 892), 2.625);
  _downloadsSuite('windows', const Size(1280, 800), 1);
  _downloadsSuite('android', const Size(412, 892), 2.625);
}
