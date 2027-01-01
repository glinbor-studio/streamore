import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/downloads_screen.dart';
import 'package:streamora/features/downloads/domain/download_item.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/artwork.dart';

import 'download_fakes.dart';

const _movie = DownloadItem(
  kind: PlaybackKind.movie,
  id: 1,
  title: 'Sintel',
  subtitle: '2010',
  extension: 'mp4',
);
const _episode = DownloadItem(
  kind: PlaybackKind.episode,
  id: 2,
  title: 'Trinity',
  subtitle: 'T1 E2 · Dos',
  seriesId: 5,
  extension: 'mp4',
);

void main() {
  late FakeDownloads fake;
  PlaybackTarget? opened;

  setUp(() {
    fake = FakeDownloads();
    opened = null;
  });

  Future<void> pump(WidgetTester tester) async {
    await fake.manager.init();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: DownloadsScreen()),
        ),
        GoRoute(
          path: '/player',
          builder: (_, state) {
            opened = state.extra! as PlaybackTarget;
            return const Scaffold(body: Text('player'));
          },
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [downloadManagerProvider.overrideWithValue(fake.manager)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Starts [item] and lets it finish or fail.
  Future<void> run(
    WidgetTester tester,
    DownloadItem item, {
    bool fail = false,
  }) async {
    await fake.manager.enqueue(item);
    await tester.pump();
    final gate = fake.engine.gates.last;
    fail ? gate.completeError(Exception('x')) : gate.complete();
    await tester.pump();
  }

  testWidgets('says so when nothing was downloaded', (tester) async {
    await pump(tester);
    expect(find.text('Aún no has descargado nada.'), findsOneWidget);
  });

  testWidgets('lists downloads with their title and label', (tester) async {
    await pump(tester);
    await run(tester, _movie);
    await run(tester, _episode);
    await tester.pumpAndSettle();

    expect(find.text('Sintel'), findsOneWidget);
    expect(find.text('Trinity'), findsOneWidget);
    expect(find.textContaining('T1 E2 · Dos'), findsOneWidget);
  });

  testWidgets('rows grow on a wide screen and stop stretching', (tester) async {
    tester.view
      ..physicalSize = const Size(1280, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(tester);
    await run(tester, _movie);
    await tester.pumpAndSettle();

    final tile = find.ancestor(
      of: find.text('Sintel'),
      matching: find.byType(Card),
    );
    expect(tester.getSize(tile).width, lessThanOrEqualTo(780));
    final artwork = find.descendant(of: tile, matching: find.byType(Artwork));
    expect(tester.getSize(artwork).width, greaterThanOrEqualTo(64));
    expect(
      tester.widget<Text>(find.text('Sintel')).style?.fontSize,
      greaterThanOrEqualTo(16),
    );
  });

  testWidgets('shows the saved cover, not the remote one', (tester) async {
    await pump(tester);
    await run(
      tester,
      const DownloadItem(
        kind: PlaybackKind.movie,
        id: 1,
        title: 'Sintel',
        extension: 'mp4',
        coverUrl: 'https://img/sintel.jpg',
      ),
    );
    await tester.pumpAndSettle();

    final art = tester.widget<Artwork>(find.byType(Artwork));
    expect(art.imageUrl, Uri.file('/dl/movie_1.cover').toString());
  });

  testWidgets('without a saved cover it draws the generated artwork', (
    tester,
  ) async {
    await pump(tester);
    await run(tester, _movie);
    await tester.pumpAndSettle();

    expect(tester.widget<Artwork>(find.byType(Artwork)).imageUrl, isNull);
  });

  testWidgets('shows progress while downloading', (tester) async {
    await pump(tester);
    await fake.manager.enqueue(_movie);
    await tester.pump();
    fake.engine.progress.single(5 * 1024 * 1024, 10 * 1024 * 1024);
    await tester.pump();

    expect(find.textContaining('50%'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('a waiting download says it is queued', (tester) async {
    await pump(tester);
    await fake.manager.enqueue(_movie);
    await fake.manager.enqueue(_episode);
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('En cola'), findsOneWidget);
  });

  testWidgets('cancelling removes a running download', (tester) async {
    await pump(tester);
    await fake.manager.enqueue(_movie);
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byKey(const Key('download-cancel-movie:1')));
    await tester.pump();

    expect(fake.manager.itemOf('movie:1'), isNull);
  });

  testWidgets('a failed download can be retried or deleted', (tester) async {
    await pump(tester);
    await run(tester, _movie, fail: true);
    await tester.pumpAndSettle();

    expect(find.textContaining('Falló'), findsOneWidget);

    await tester.tap(find.byKey(const Key('download-retry-movie:1')));
    await tester.pump();
    await tester.pump();
    expect(fake.engine.gates, hasLength(2));
    expect(fake.manager.itemOf('movie:1')!.status, DownloadStatus.downloading);
  });

  testWidgets('delete is drawn as a destructive action, in red', (
    tester,
  ) async {
    await pump(tester);
    await run(tester, _movie);
    await tester.pumpAndSettle();

    final icon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('download-delete-movie:1')),
        matching: find.byType(Icon),
      ),
    );
    expect(icon.color, AppColors.live);

    await tester.tap(find.byKey(const Key('download-delete-movie:1')));
    await tester.pumpAndSettle();
    final confirm = tester.widget<Text>(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Eliminar'),
      ),
    );
    expect(confirm.style?.color, AppColors.live);
  });

  testWidgets('deleting a finished download asks first', (tester) async {
    await pump(tester);
    await run(tester, _movie);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('download-delete-movie:1')));
    await tester.pumpAndSettle();
    expect(find.text('¿Eliminar la descarga?'), findsOneWidget);
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();

    expect(fake.manager.itemOf('movie:1'), isNull);
    expect(fake.storage.files, isEmpty);
  });

  testWidgets('tapping a finished download plays the local file', (
    tester,
  ) async {
    await pump(tester);
    await run(tester, _episode);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Trinity'));
    await tester.pumpAndSettle();

    expect(opened!.kind, PlaybackKind.episode);
    expect(opened!.id, 2);
    expect(opened!.seriesId, 5);
    expect(opened!.url, '/dl/episode_2.mp4');
  });

  testWidgets('a download that is not finished does not open the player', (
    tester,
  ) async {
    await pump(tester);
    await fake.manager.enqueue(_movie);
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('Sintel'));
    await tester.pump();

    expect(opened, isNull);
  });

  testWidgets('a finished download whose file vanished says so', (
    tester,
  ) async {
    await pump(tester);
    await run(tester, _movie);
    fake.storage.files.clear();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sintel'));
    await tester.pumpAndSettle();

    expect(opened, isNull);
    expect(find.text('No se encuentra el archivo.'), findsOneWidget);
  });
}
