// Renders the M3U sign-in and the catalog a playlist produces:
// Live, Movies and Series from one fictional list, over the real app.
//
// Separate file on purpose: the screenshots action copies the PR
// tests onto the base to render the "before" side, and the M3U
// repository does not exist there yet, so this file fails to load on
// the base and its screens publish as new while the rest still
// render their before.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/catalog/data/m3u_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/m3u_playlist.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';

import '../features/auth/fakes.dart';

import 'screenshot_harness.dart';
import 'screenshots_test.dart';

const _playlist = '''
#EXTM3U url-tvg="https://example.com/guia.xml"
#EXTINF:-1 tvg-id="nova.deportes" group-title="Deportes",Nova Deportes 1
https://example.com/live/nova1.m3u8
#EXTINF:-1 group-title="Deportes",Fútbol Arena
https://example.com/live/arena.m3u8
#EXTINF:-1 group-title="Noticias",Aurora Noticias 24
https://example.com/live/aurora.m3u8
#EXTINF:-1 group-title="Noticias",Mundo en directo
https://example.com/live/mundo.m3u8
#EXTINF:-1 group-title="Cine",Cine Aurora
https://example.com/live/cine.m3u8
#EXTINF:-1 group-title="Cine",Clásicos del cine
https://example.com/live/clasicos.m3u8
#EXTINF:-1 group-title="Acción",La gran aventura (2024)
https://example.com/movie/user/pass/101.mp4
#EXTINF:-1 group-title="Acción",Ruta de medianoche (2023)
https://example.com/movie/user/pass/102.mp4
#EXTINF:-1 group-title="Acción",El último faro (2022)
https://example.com/movie/user/pass/103.mp4
#EXTINF:-1 group-title="Drama",Cartas al puerto (2024)
https://example.com/movie/user/pass/104.mp4
#EXTINF:-1 group-title="Drama",La casa de la colina (2021)
https://example.com/movie/user/pass/105.mp4
#EXTINF:-1 group-title="Drama",Verano en la bahía (2023)
https://example.com/movie/user/pass/106.mp4
#EXTINF:-1 group-title="Series",Puerto azul S01E01
https://example.com/series/user/pass/201.mkv
#EXTINF:-1 group-title="Series",Puerto azul S01E02
https://example.com/series/user/pass/202.mkv
#EXTINF:-1 group-title="Series",Señal carmesí S01E01
https://example.com/series/user/pass/203.mkv
#EXTINF:-1 group-title="Series",La bahía S02E01
https://example.com/series/user/pass/204.mkv
''';

const _liveOnlyPlaylist = '''
#EXTM3U
#EXTINF:-1 group-title="Noticias",Aurora Noticias 24
https://example.com/live/aurora.m3u8
#EXTINF:-1 group-title="Deportes",Nova Deportes 1
https://example.com/live/nova1.m3u8
''';

EpgGuide _guide() {
  final now = clock.now();
  return EpgGuide({
    'nova.deportes': [
      EpgProgramme(
        channelId: 'nova.deportes',
        title: 'Partido en directo',
        start: now.subtract(const Duration(minutes: 30)),
        end: now.add(const Duration(minutes: 30)),
      ),
    ],
  });
}

void _m3uSuite(String platform, Size size, double dpr) {
  testScreenshots('$platform m3u screenshots', (tester) async {
    await loadScreenshotFonts(tester);
    await pumpScreenshotApp(
      tester,
      size,
      dpr,
      trending: null,
      extraOverrides: [isM3uCatalogProvider.overrideWithValue(true)],
      authRepository: XtreamAuthRepository(
        store: FakeCredentialStore(),
        checker: (_) async {},
        validateM3u: (_) async {},
      ),
      catalog: M3uCatalogRepository(
        playlistUrl: 'https://example.com/lista.m3u',
        loadPlaylist: (_) async => M3uPlaylist.parse(_playlist),
        loadGuide: (_) async => _guide(),
      ),
    );

    await tester.tap(find.byKey(const Key('source-m3u')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('playlist-url')),
      'https://example.com/lista.m3u',
    );
    await shotScreenshot(tester, '$platform-25-login-m3u', dpr);

    await tester.tap(find.byKey(const Key('login')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav-live')));
    await tester.pumpAndSettle();
    await shotScreenshot(tester, '$platform-25-m3u-live', dpr);

    await tester.tap(find.byKey(const Key('nav-movies')));
    await tester.pumpAndSettle();
    await shotScreenshot(tester, '$platform-25-m3u-movies', dpr);

    await tester.tap(find.byKey(const Key('nav-series')));
    await tester.pumpAndSettle();
    await shotScreenshot(tester, '$platform-25-m3u-series', dpr);
  });
}

void _m3uEmptySuite(String platform, Size size, double dpr) {
  testScreenshots('$platform m3u empty screenshots', (tester) async {
    await loadScreenshotFonts(tester);
    await pumpScreenshotApp(
      tester,
      size,
      dpr,
      trending: null,
      extraOverrides: [isM3uCatalogProvider.overrideWithValue(true)],
      authRepository: XtreamAuthRepository(
        store: FakeCredentialStore(),
        checker: (_) async {},
        validateM3u: (_) async {},
      ),
      catalog: M3uCatalogRepository(
        playlistUrl: 'https://example.com/directo.m3u',
        loadPlaylist: (_) async => M3uPlaylist.parse(_liveOnlyPlaylist),
        loadGuide: (_) async => EpgGuide.empty,
      ),
    );

    await tester.tap(find.byKey(const Key('source-m3u')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('playlist-url')),
      'https://example.com/directo.m3u',
    );
    await tester.tap(find.byKey(const Key('login')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav-movies')));
    await tester.pumpAndSettle();
    await shotScreenshot(tester, '$platform-26-m3u-movies-empty', dpr);

    await tester.tap(find.byKey(const Key('nav-series')));
    await tester.pumpAndSettle();
    await shotScreenshot(tester, '$platform-26-m3u-series-empty', dpr);
  });
}

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  _m3uSuite('windows', const Size(1280, 800), 1);
  _m3uSuite('android', const Size(412, 892), 2.625);
  _m3uEmptySuite('windows', const Size(1280, 800), 1);
  _m3uEmptySuite('android', const Size(412, 892), 2.625);
}
