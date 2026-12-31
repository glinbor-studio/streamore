// Microsoft Store screenshots: the real app UI rendered at 1920x1080
// with a rich, fully fictitious catalog fed through the data layer
// (artwork in test/screenshots/store_art, synthetic EPG, seeded
// library). Nothing is composited over the UI; whatever shows is
// what the app draws. No real provider, brands or people.
//
// The Microsoft Store ones are skipped unless STORE_SCREENSHOTS_DIR is
// set, so CI never renders them. The Amazon Appstore ones (television
// and artwork) also render in CI. Regenerate everything with
// tool/generate_store_assets.sh; see docs/screenshots/*/README.md.
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/app/watched.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/prefs_channel_prefs_repository.dart';
import 'package:streamora/features/catalog/domain/catalog_repository.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/trending.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/library/data/prefs_library_repository.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/data/prefs_watched_repository.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/channel_list_panel.dart';
import 'package:streamora/features/player/presentation/desktop_shortcuts.dart';
import 'package:streamora/features/player/presentation/desktop_video_controls.dart';
import 'package:streamora/features/player/presentation/episode_label.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/features/player/presentation/track_choices.dart';
import 'package:streamora/main.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/logo.dart';

import '../app/download_fakes.dart';
import '../features/auth/fakes.dart';
import 'screenshot_harness.dart';

final String _artDir = '${Directory.current.path}/test/screenshots/store_art';

String _art(String name) => Uri.file('$_artDir/$name.jpg').toString();

// ---------------------------------------------------------------------
// Fictitious catalog
// ---------------------------------------------------------------------

/// (id, slug, name, category, quality suffixes best-first, programme,
/// minutes already elapsed, programme length in minutes)
const _channels = <(int, String, String, int, List<String>, String, int, int)>[
  (
    100,
    'aurora',
    'Aurora Noticias 24',
    1,
    ['Full HD', 'HD'],
    'Boletín de la tarde',
    18,
    60,
  ),
  (112, 'infantil', 'TV infantil', 4, ['HD'], 'Dibujos en directo', 32, 45),
  (
    115,
    'musica',
    'Música en vivo',
    5,
    ['Full HD'],
    'Concierto en directo',
    47,
    120,
  ),
  (103, 'resumen', 'Resumen diario', 1, ['HD'], 'Lo más visto del día', 9, 30),
  (
    104,
    'nova1',
    'Nova Deportes 1',
    2,
    ['Full HD', 'HD', 'SD'],
    'Partido en directo',
    63,
    115,
  ),
  (
    105,
    'nova2',
    'Nova Deportes 2',
    2,
    ['Full HD', 'HD'],
    'Motor en directo',
    24,
    90,
  ),
  (118, 'oceano', 'Océano azul', 6, ['HD'], 'Ballenas del Pacífico', 41, 55),
  (119, 'cosmos', 'Cosmos', 6, ['Full HD'], 'Viaje a las estrellas', 12, 60),
  (
    107,
    'aventura',
    'Aventura extrema',
    2,
    ['HD'],
    'Descenso en directo',
    5,
    50,
  ),
  (
    101,
    'informe',
    'Informe global',
    1,
    ['HD'],
    'La ciudad que no duerme',
    28,
    60,
  ),
  (
    117,
    'tierra',
    'Tierra salvaje',
    6,
    ['Full HD'],
    'Sabana al atardecer',
    36,
    60,
  ),
  (108, 'clasicos', 'Clásicos del cine', 3, ['HD'], 'Cine en directo', 52, 105),
  (106, 'arena', 'Fútbol Arena', 2, ['Full HD'], 'Previa del derbi', 14, 45),
  (120, 'cocina', 'Cocina en casa', 7, ['HD'], 'Recetas en directo', 21, 40),
  (
    109,
    'nocturno',
    'Cine nocturno',
    3,
    ['Full HD'],
    'Sesión de medianoche',
    44,
    110,
  ),
  (102, 'metro', 'Metro en directo', 1, [''], 'Tráfico y tiempo', 3, 30),
  (113, 'planeta', 'Planeta de dibujos', 4, [''], 'Aventuras animadas', 16, 35),
  (116, 'ritmo', 'Radio Ritmo TV', 5, ['HD'], 'Éxitos sin parar', 58, 120),
  (110, 'accion', 'Acción máxima', 3, ['HD'], 'Persecución final', 39, 95),
  (121, 'historia', 'Historia viva', 6, ['HD'], 'Imperios antiguos', 26, 60),
  (122, 'viajes', 'Mundo viajero', 6, ['Full HD'], 'Trenes del mundo', 8, 50),
  (123, 'ciencia', 'Ciencia hoy', 6, ['HD'], 'Misión orbital', 33, 60),
];

/// (id, slug, title, category, year, rating)
const _movies = <(int, String, String, int, String, double)>[
  (1, 'reino', 'Reino de papel', 4, '2024', 8.4),
  (2, 'neon', 'Neón y ceniza', 2, '2024', 8.6),
  (3, 'orbita', 'Órbita ardiente', 2, '2023', 7.8),
  (4, 'guerrero', 'Guerrero de arena', 1, '2023', 8.2),
  (5, 'archivo', 'Archivo carmesí', 5, '2022', 8.8),
  (6, 'jardin', 'Jardín ardiente', 1, '2024', 9.0),
  (7, 'maquina', 'Última máquina', 2, '2024', 7.9),
  (8, 'frontera', 'Frontera dorada', 5, '2021', 8.9),
  (9, 'senal-helada', 'Señal helada', 1, '2023', 7.6),
  (10, 'acero', 'Acero titánico', 2, '2022', 8.3),
  (11, 'marea', 'Marea negra', 3, '2021', 7.9),
  (12, 'corte', 'La corte dorada', 3, '2024', 7.9),
  (13, 'abismo', 'Abismo', 5, '2023', 8.0),
  (14, 'selva', 'Selva profunda', 1, '2023', 8.1),
  (15, 'polvo', 'Polvo y gloria', 3, '2022', 8.1),
  (16, 'legion', 'Legión carmesí', 1, '2024', 8.7),
  (17, 'isla', 'Isla en llamas', 4, '2023', 8.4),
  (18, 'puerto', 'Último puerto', 5, '2024', 7.7),
  (19, 'temporada', 'Temporada silenciosa', 4, '2024', 7.7),
  (20, 'fuego', 'Fuego lento', 3, '2024', 7.8),
];

/// (id, slug, title, category, year, rating)
const _series = <(int, String, String, int, String, double)>[
  (500, 'senal-carmesi', 'Señal carmesí', 3, '2024', 8.8),
  (501, 'maquina-oculta', 'Máquina oculta', 2, '2023', 9.1),
  (502, 'orbita-carmesi', 'Órbita carmesí', 2, '2023', 8.2),
  (503, 'viaje', 'Viaje lejano', 1, '2025', 8.2),
  (504, 'espejo', 'Espejo dorado', 3, '2024', 7.6),
  (505, 'puerto', 'Último puerto', 3, '2025', 7.4),
  (506, 'temporada', 'Temporada silenciosa', 3, '2024', 7.7),
  (507, 'polvo', 'Polvo y gloria', 3, '2023', 8.1),
  (508, 'legion', 'Legión carmesí', 1, '2024', 8.7),
  (509, 'acero-nieve', 'Acero y nieve', 1, '2024', 8.0),
  (510, 'maquina-medianoche', 'Máquina de medianoche', 2, '2022', 8.5),
  (511, 'puerto-medianoche', 'Puerto de medianoche', 3, '2021', 7.9),
  (512, 'fuego', 'Fuego lento', 3, '2024', 7.8),
  (513, 'isla', 'Isla en llamas', 1, '2023', 8.4),
  (514, 'reino', 'Reino de papel', 4, '2024', 8.6),
  (515, 'neon', 'Neón y ceniza', 2, '2024', 8.9),
];

class _StoreCatalog implements CatalogRepository {
  @override
  Future<List<MediaCategory>> liveCategories() async => const [
    MediaCategory(id: 1, name: 'Noticias'),
    MediaCategory(id: 2, name: 'Deportes'),
    MediaCategory(id: 3, name: 'Cine'),
    MediaCategory(id: 4, name: 'Infantil'),
    MediaCategory(id: 5, name: 'Música'),
    MediaCategory(id: 6, name: 'Documentales'),
    MediaCategory(id: 7, name: 'Cocina y hogar'),
  ];

  @override
  Future<List<LiveChannel>> liveChannels() async => [
    for (final (id, slug, name, cat, qualities, _, _, _) in _channels)
      for (final (i, q) in qualities.indexed)
        LiveChannel(
          id: id * 10 + i,
          title: q.isEmpty ? name : '$name $q',
          categoryId: cat,
          logoUrl: _art('logo-$slug'),
          directUrl: 'demo',
          epgChannelId: 'store-$id',
        ),
  ];

  @override
  Future<EpgGuide> liveGuide() async {
    final now = clock.now();
    return EpgGuide({
      for (final (i, (id, _, _, _, _, programme, elapsed, length))
          in _channels.indexed)
        'store-$id': [
          EpgProgramme(
            channelId: 'store-$id',
            title: programme,
            start: now.subtract(Duration(minutes: elapsed)),
            end: now.add(Duration(minutes: length - elapsed)),
          ),
          // Later programmes borrow the titles of other channels.
          for (var next = 0; next < 4; next++)
            EpgProgramme(
              channelId: 'store-$id',
              title: _channels[(i + 5 * (next + 1)) % _channels.length].$6,
              start: now.add(Duration(minutes: length - elapsed + 50 * next)),
              end: now.add(
                Duration(minutes: length - elapsed + 50 * (next + 1)),
              ),
            ),
        ],
    });
  }

  @override
  Future<List<EpgProgramme>> channelGuide(LiveChannel channel) async =>
      (await liveGuide()).programmesFor([channel.epgChannelId]);

  @override
  Future<List<MediaCategory>> movieCategories() async => const [
    MediaCategory(id: 1, name: 'Acción'),
    MediaCategory(id: 2, name: 'Ciencia ficción'),
    MediaCategory(id: 3, name: 'Drama'),
    MediaCategory(id: 4, name: 'Fantasía'),
    MediaCategory(id: 5, name: 'Misterio'),
  ];

  @override
  Future<List<Movie>> movies() async => [
    for (final (id, slug, title, cat, year, rating) in _movies)
      Movie(
        id: id,
        title: title,
        categoryId: cat,
        year: year,
        rating: rating,
        posterUrl: _art('poster-$slug'),
        directUrl: 'demo',
        genre: 'Fantasía',
        plot:
            'Una joven cartógrafa y un dragón de papel cruzan un '
            'reino que se deshace para salvar el último mapa del mundo.',
      ),
  ];

  @override
  Future<MovieDetail> movieDetail(Movie movie) async => MovieDetail(
    plot:
        'Una joven cartógrafa y un dragón de papel cruzan un reino '
        'que se deshace para salvar el último mapa del mundo. Cada '
        'frontera que dibuja se vuelve real, y cada error, una '
        'tormenta. Una aventura luminosa sobre crecer y soltar.',
    genre: 'Fantasía · Aventura',
    cast: 'Lucía Ferrer, Marco Aguilar, Inés Robles',
    director: 'Elena Vidal',
    duration: '1 h 47 min',
    backdropUrl: _art('dragon-wide'),
  );

  @override
  Future<List<MediaCategory>> seriesCategories() async => const [
    MediaCategory(id: 1, name: 'Acción'),
    MediaCategory(id: 2, name: 'Ciencia ficción'),
    MediaCategory(id: 3, name: 'Drama'),
    MediaCategory(id: 4, name: 'Fantasía'),
  ];

  @override
  Future<List<Series>> series() async => [
    for (final (id, slug, title, cat, year, rating) in _series)
      Series(
        id: id,
        title: title,
        categoryId: cat,
        year: year,
        rating: rating,
        coverUrl: _art('poster-$slug'),
        backdropUrl: _art('dragon-wide'),
        genre: 'Drama',
        plot: 'Un faro, una señal y una ciudad que guarda secretos.',
      ),
  ];

  @override
  Future<SeriesDetail> seriesDetail(Series series) async => SeriesDetail(
    series: series,
    episodesBySeason: {
      1: [
        for (var e = 1; e <= 8; e++)
          Episode(
            id: series.id * 100 + e,
            season: 1,
            number: e,
            title: 'Episodio $e',
            duration: '5$e min',
            directUrl: 'demo',
          ),
      ],
    },
  );

  @override
  String liveUrl(LiveChannel channel) => 'demo';

  @override
  String movieUrl(Movie movie) => 'demo';

  @override
  String episodeUrl(Episode episode) => 'demo';
}

class _StoreTrending implements TrendingSource {
  @override
  Future<List<TrendingTitle>> movies() async => [
    for (final (i, m) in _movies.take(10).indexed)
      TrendingTitle(tmdbId: i + 1, rank: i, title: m.$3, year: int.parse(m.$5)),
  ];

  @override
  Future<List<TrendingTitle>> series() async => [
    for (final (i, s) in _series.take(10).indexed)
      TrendingTitle(
        tmdbId: i + 101,
        rank: i,
        title: s.$3,
        year: int.parse(s.$5),
      ),
  ];
}

/// Library seed: built-in folders plus themed folders, each with
/// several titles so covers render as real mosaics and counts are real.
String _librarySeed() {
  final folders = <(String, String, List<(String, int)>)>[
    (
      'favoritas',
      'Favoritas',
      [
        ('movie', 1),
        ('movie', 5),
        ('series', 500),
        ('movie', 6),
        ('series', 501),
        ('movie', 2),
      ],
    ),
    (
      'finde',
      'Para el finde',
      [
        ('movie', 4),
        ('movie', 9),
        ('movie', 14),
        ('series', 503),
        ('movie', 17),
      ],
    ),
    (
      'aventura',
      'Aventura',
      [
        ('movie', 14),
        ('movie', 17),
        ('series', 503),
        ('movie', 1),
        ('movie', 6),
        ('series', 514),
        ('movie', 4),
      ],
    ),
    (
      'scifi',
      'Ciencia ficción',
      [
        ('movie', 2),
        ('movie', 3),
        ('movie', 7),
        ('movie', 10),
        ('series', 501),
        ('series', 502),
        ('series', 515),
        ('movie', 13),
      ],
    ),
    (
      'familia',
      'Para ver en familia',
      [('movie', 1), ('movie', 17), ('series', 514), ('movie', 19)],
    ),
    ('terror', 'Terror', [('movie', 5), ('movie', 13), ('series', 500)]),
    (
      'cocina',
      'Cocina',
      [
        ('movie', 20),
        ('series', 512),
        ('movie', 12),
        ('series', 504),
        ('movie', 11),
        ('series', 511),
      ],
    ),
    (
      'drama',
      'Drama',
      [
        ('movie', 11),
        ('movie', 12),
        ('movie', 15),
        ('series', 504),
        ('series', 507),
        ('movie', 20),
        ('series', 506),
      ],
    ),
    (
      'accion',
      'Acción',
      [
        ('movie', 4),
        ('movie', 6),
        ('movie', 9),
        ('movie', 14),
        ('series', 508),
        ('series', 509),
        ('series', 513),
        ('movie', 16),
        ('movie', 17),
        ('series', 503),
      ],
    ),
    (
      'misterio',
      'Misterio',
      [('movie', 5), ('movie', 8), ('movie', 13), ('movie', 18)],
    ),
    (
      'viajes',
      'Viajes',
      [
        ('movie', 11),
        ('movie', 14),
        ('series', 503),
        ('movie', 3),
        ('series', 511),
        ('movie', 17),
      ],
    ),
    (
      'historia',
      'Historia',
      [
        ('movie', 16),
        ('series', 508),
        ('movie', 12),
        ('series', 504),
        ('movie', 15),
      ],
    ),
    (
      'clasicos',
      'Clásicos',
      [
        ('movie', 8),
        ('movie', 11),
        ('movie', 12),
        ('series', 511),
        ('movie', 15),
        ('series', 504),
        ('movie', 18),
        ('series', 505),
        ('movie', 20),
      ],
    ),
    (
      'animacion',
      'Animación',
      [
        ('movie', 1),
        ('series', 514),
        ('movie', 17),
        ('movie', 19),
        ('series', 503),
      ],
    ),
    (
      'fantasia',
      'Fantasía',
      [
        ('movie', 1),
        ('movie', 17),
        ('movie', 19),
        ('series', 514),
        ('movie', 6),
        ('series', 513),
      ],
    ),
    (
      'deportes',
      'Deportes',
      [('movie', 4), ('series', 509), ('movie', 16), ('series', 508)],
    ),
    (
      'musica',
      'Música',
      [
        ('movie', 20),
        ('series', 512),
        ('movie', 12),
        ('series', 504),
        ('movie', 2),
      ],
    ),
    (
      'naturaleza',
      'Naturaleza',
      [
        ('movie', 14),
        ('movie', 13),
        ('series', 503),
        ('movie', 19),
        ('series', 506),
      ],
    ),
    (
      'infantil',
      'Infantil',
      [('movie', 1), ('movie', 17), ('series', 514), ('movie', 19)],
    ),
    (
      'repetir',
      'Para repetir',
      [
        ('movie', 5),
        ('movie', 8),
        ('series', 500),
        ('movie', 2),
        ('series', 515),
        ('movie', 6),
        ('series', 501),
      ],
    ),
    (
      'docs',
      'Documentales',
      [
        ('movie', 13),
        ('movie', 14),
        ('series', 503),
        ('movie', 18),
        ('series', 506),
        ('movie', 19),
      ],
    ),
  ];
  var added = 1000;
  Map<String, Object?> item(String kind, int id, String folder) => {
    'key': '$kind:$id',
    'kind': kind,
    'id': id,
    'folderId': folder,
    'addedAtMs': added += 7,
  };
  return jsonEncode({
    'folders': [
      for (final (id, name, _) in folders) {'id': id, 'name': name},
    ],
    'items': [
      for (final m in _movies.take(8)) item('movie', m.$1, 'movies'),
      for (final s in _series.take(6)) item('series', s.$1, 'series'),
      for (final (id, _, items) in folders)
        for (final (kind, ref) in items) item(kind, ref, id),
    ],
    'sorts': <String, Object>{},
  });
}

Future<void> _pumpStore(WidgetTester tester, {bool television = false}) async {
  tester.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = television ? 2 : 1;
  addTearDown(tester.view.reset);
  final downloads = FakeDownloads();
  await downloads.manager.init();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (television) televisionProvider.overrideWith((ref) => true),
        libraryRepositoryProvider.overrideWithValue(
          PrefsLibraryRepository(
            reader: () => Future.syncValue(_librarySeed()),
            writer: (_) => Future.value(),
          ),
        ),
        progressRepositoryProvider.overrideWithValue(
          PrefsProgressRepository(
            reader: () => Future.syncValue('[]'),
            writer: (_) => Future.value(),
          ),
        ),
        watchedRepositoryProvider.overrideWithValue(
          PrefsWatchedRepository(
            reader: () => Future.syncValue('[]'),
            writer: (_) => Future.value(),
          ),
        ),
        channelPrefsRepositoryProvider.overrideWithValue(
          PrefsChannelPrefsRepository(
            reader: () => Future.syncValue(
              jsonEncode({
                // Best-copy ids (channel id * 10).
                'favorites': [1040, 1080, 1170, 1000, 1120, 1200],
                'recent': [1060, 1050, 1010, 1180, 1190, 1070],
              }),
            ),
            writer: (_) => Future.value(),
          ),
        ),
        trendingSourceProvider.overrideWithValue(_StoreTrending()),
        downloadManagerProvider.overrideWithValue(downloads.manager),
        authRepositoryProvider.overrideWithValue(
          XtreamAuthRepository(
            store: FakeCredentialStore(),
            checker: (_) async {},
          ),
        ),
        catalogRepositoryProvider.overrideWithValue(_StoreCatalog()),
      ],
      child: RepaintBoundary(
        key: screenshotBoundary,
        child: const StreamoraApp(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// File artwork decodes on real async; give it real time, then paint.
Future<void> _artSettled(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 3)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// Precaches every artwork file so cards paint with art, not fallback.
Future<void> _precacheArt(WidgetTester tester) async {
  late BuildContext ctx;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) {
          ctx = context;
          return const SizedBox();
        },
      ),
    ),
  );
  await tester.runAsync(() async {
    final files = Directory(_artDir)
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.jpg'));
    await Future.wait([
      for (final f in files) precacheImage(FileImage(f), ctx),
    ]);
  });
}

final String? _storeDir = Platform.environment['STORE_SCREENSHOTS_DIR'];

/// Next to the Microsoft Store ones, or with the rest of the CI captures.
final String? _amazonDir = _storeDir == null
    ? screenshotsDir
    : '$_storeDir/../amazon';

Future<void> _press(WidgetTester tester, List<LogicalKeyboardKey> keys) async {
  for (final key in keys) {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }
}

/// Television captures and artwork of the Amazon Appstore listing.
void _amazonSuite() {
  const right = LogicalKeyboardKey.arrowRight;

  testScreenshots('amazon television screenshots', (tester) async {
    Future<void> shot(String name) async {
      await _artSettled(tester);
      await shotScreenshot(tester, 'amazon-$name', 2, dir: _amazonDir);
    }

    Future<void> open(String section) async {
      await tester.tap(find.byKey(Key('nav-$section')));
      await tester.pumpAndSettle();
      await _artSettled(tester);
    }

    await loadScreenshotFonts(tester);
    await _precacheArt(tester);
    await _pumpStore(tester, television: true);
    await tester.ensureVisible(find.byKey(const Key('demo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('demo')));
    await tester.pumpAndSettle();
    await _artSettled(tester);

    await _press(tester, [right, right]);
    await shot('04-peliculas');

    await tester.tap(
      find
          .byWidgetPredicate(
            (w) => w is PosterCard && w.title == 'Reino de papel',
          )
          .hitTestable()
          .first,
    );
    await tester.pumpAndSettle();
    await shot('05-ficha');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await open('series');
    await _press(tester, [right, right]);
    await shot('06-series');

    await open('library');
    await _press(tester, [right]);
    await shot('07-mi-lista');

    await open('live');
    await _press(tester, [right, right]);
    await shot('01-directo');

    await tester.tap(find.byKey(const Key('live-view-guide')));
    await tester.pumpAndSettle();
    await shot('02-guia');
  });

  testScreenshots('amazon television player screenshot', (tester) async {
    await loadScreenshotFonts(tester);
    await _precacheArt(tester);
    tester.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final now = clock.now();
    late BuildContext panelContext;
    await tester.pumpWidget(
      RepaintBoundary(
        key: screenshotBoundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                panelContext = context;
                return SizedBox.expand(
                  child: Image.file(
                    File('$_artDir/stadium-1080.jpg'),
                    fit: BoxFit.cover,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    showChannelList(
      panelContext,
      channels: [
        for (final (id, slug, name, _, qualities, _, _, _) in _channels)
          PlaybackTarget(
            kind: PlaybackKind.live,
            id: id,
            title: name,
            subtitle: qualities.first.isEmpty ? 'Estándar' : qualities.first,
            url: 'demo',
            imageUrl: _art('logo-$slug'),
          ),
      ],
      currentId: 104,
      programmes: {
        for (final (id, _, _, _, _, programme, elapsed, length) in _channels)
          id: EpgProgramme(
            channelId: 'store-$id',
            title: programme,
            start: now.subtract(Duration(minutes: elapsed)),
            end: now.add(Duration(minutes: length - elapsed)),
          ),
      },
      onPick: (_) {},
    ).ignore();
    await tester.pumpAndSettle();
    await _press(tester, [
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
    ]);
    await _artSettled(tester);
    await shotScreenshot(
      tester,
      'amazon-03-reproductor-canales',
      2,
      dir: _amazonDir,
    );
  });

  testScreenshots('amazon artwork', (tester) async {
    addTearDown(tester.view.reset);
    Future<void> art(String name, Size size, Widget child) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(key: screenshotBoundary, child: child),
        ),
      );
      await _artSettled(tester);
      await captureScreenshot(tester, 'amazon-$name', 1, dir: _amazonDir);
    }

    await loadScreenshotFonts(tester);
    await _precacheArt(tester);

    // Logo and name inside the 882x448 safe area, without a slogan.
    await art(
      'icono-tv-1280x720',
      const Size(1280, 720),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF3A3A42), AppColors.background],
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            StreamoraLogo(size: 260),
            SizedBox(width: 12),
            Text(
              'Streamore',
              style: TextStyle(
                fontFamily: 'Archivo',
                fontSize: 104,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
              ),
            ),
          ],
        ),
      ),
    );

    // Amazon allows neither logos nor titles in the background.
    const posters = [
      ['frontera', 'neon', 'jardin', 'acero-nieve', 'orbita', 'selva'],
      ['legion', 'reino', 'guerrero', 'maquina', 'isla', 'archivo'],
    ];
    await art(
      'fondo-1920x1080',
      const Size(1920, 1080),
      ColoredBox(
        color: AppColors.background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                for (final row in posters)
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final poster in row)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Image.file(
                                File('$_artDir/poster-$poster.jpg'),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xCC0A0A0B), Color(0x4D0A0A0B)],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final icon = FileImage(
      File('${Directory.current.path}/assets/brand/icon-1024.png'),
    );
    for (final side in [512, 114]) {
      await art(
        'icono-$side',
        Size.square(side.toDouble()),
        Image(image: icon, filterQuality: FilterQuality.medium),
      );
    }
  });
}

void main() {
  if (_amazonDir != null) _amazonSuite();
  if (_storeDir == null) {
    test('store screenshots skipped', () {}, skip: true);
    return;
  }

  testScreenshots('store app screenshots', (tester) async {
    await loadScreenshotFonts(tester);
    await _precacheArt(tester);
    await _pumpStore(tester);
    await tester.tap(find.byKey(const Key('demo')));
    await tester.pumpAndSettle();
    // Let file artwork decode.
    await _artSettled(tester);

    // 03 Movies with trending.
    await shotScreenshot(tester, '03-peliculas-tendencias', 1, dir: _storeDir);

    // 04 Movie detail (Reino de papel, first trending card).
    final reino = find
        .byWidgetPredicate(
          (w) => w is PosterCard && w.title == 'Reino de papel',
        )
        .hitTestable();
    await tester.tap(reino.first);
    await tester.pumpAndSettle();
    await _artSettled(tester);
    await shotScreenshot(tester, '04-ficha-pelicula', 1, dir: _storeDir);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // 05 Series.
    await tester.tap(find.byKey(const Key('nav-series')));
    await tester.pumpAndSettle();
    await _artSettled(tester);
    await shotScreenshot(tester, '05-series', 1, dir: _storeDir);

    // 01 Live with EPG.
    await tester.tap(find.byKey(const Key('nav-live')));
    await tester.pumpAndSettle();
    await _artSettled(tester);
    await shotScreenshot(tester, '01-directo-epg', 1, dir: _storeDir);

    // 06 Library.
    await tester.tap(find.byKey(const Key('nav-library')));
    await tester.pumpAndSettle();
    await _artSettled(tester);
    await shotScreenshot(tester, '06-mi-lista', 1, dir: _storeDir);
  });

  testScreenshots('store player screenshot', (tester) async {
    await loadScreenshotFonts(tester);
    await _precacheArt(tester);
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final labels = ValueNotifier(
      const EpisodeLabels(current: 'Nova Deportes 1'),
    );
    final choices = ValueNotifier<TrackChoices>((
      audio: false,
      subtitles: false,
    ));
    addTearDown(labels.dispose);
    addTearDown(choices.dispose);
    final channels = [
      for (final (id, slug, name, _, qualities, _, _, _) in _channels)
        PlaybackTarget(
          kind: PlaybackKind.live,
          id: id * 10,
          title: name,
          subtitle: qualities.first.isEmpty ? 'Estándar' : qualities.first,
          url: 'demo',
          imageUrl: _art('logo-$slug'),
        ),
    ];
    late BuildContext panelContext;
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
      isLive: true,
      labels: labels,
      onBack: () {},
      onSubtitles: () {},
      onAudio: () {},
      onToggleFit: () {},
      choices: choices,
      onPreviousChannel: () {},
      onNextChannel: () {},
      onChannels: () => showChannelList(
        panelContext,
        channels: channels,
        currentId: 1040,
        onPick: (_) {},
      ),
    );
    Widget substitute(Widget w) => switch (w) {
      MaterialDesktopPlayOrPauseButton() => IconButton(
        icon: const Icon(Icons.pause),
        color: Colors.white,
        onPressed: () {},
      ),
      MaterialDesktopVolumeButton() => IconButton(
        icon: const Icon(Icons.volume_up),
        color: Colors.white,
        onPressed: () {},
      ),
      MaterialDesktopFullscreenButton() => IconButton(
        icon: const Icon(Icons.fullscreen),
        color: Colors.white,
        onPressed: () {},
      ),
      _ => w,
    };
    await tester.pumpWidget(
      RepaintBoundary(
        key: screenshotBoundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                Image.file(
                  File('$_artDir/stadium-1080.jpg'),
                  fit: BoxFit.cover,
                ),
                Builder(
                  builder: (context) {
                    panelContext = context;
                    return ColoredBox(
                      color: const Color(0x66000000),
                      child: Column(
                        children: [
                          SafeArea(child: Row(children: theme.topButtonBar)),
                          const Spacer(),
                          Row(
                            children: [
                              for (final w in theme.bottomButtonBar)
                                substitute(w),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _artSettled(tester);
    await tester.tap(find.byKey(const Key('player-channels')));
    await tester.pumpAndSettle();
    await _artSettled(tester);
    await shotScreenshot(
      tester,
      '02-reproductor-lista-canales',
      1,
      dir: _storeDir,
    );
  });
}
