import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/movie_detail_screen.dart';
import 'package:streamora/features/library/data/prefs_library_repository.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';

import '../../app/download_fakes.dart';

void main() {
  late String blob;

  Future<void> pumpMovie(
    WidgetTester tester, {
    List<WatchProgress> progress = const [],
  }) async {
    final movie = Movie(id: 1, title: 'Big Buck Bunny');
    final fake = FakeDownloads();
    await fake.manager.init();
    blob = jsonEncode([for (final p in progress) p.toJson()]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          downloadManagerProvider.overrideWithValue(fake.manager),
          progressRepositoryProvider.overrideWithValue(
            PrefsProgressRepository(
              reader: () async => blob,
              writer: (value) async => blob = value,
            ),
          ),
          libraryRepositoryProvider.overrideWithValue(
            PrefsLibraryRepository(
              reader: Future.value,
              writer: (_) => Future.value(),
            ),
          ),
          movieDetailProvider(movie)
              .overrideWith((ref) async => const MovieDetail()),
        ],
        child: MaterialApp(home: MovieDetailScreen(movie: movie)),
      ),
    );
    await tester.pumpAndSettle();
  }

  WatchProgress movieProgress({required int positionMs}) => WatchProgress(
    key: 'movie:1',
    kind: PlaybackKind.movie,
    id: 1,
    title: 'Big Buck Bunny',
    positionMs: positionMs,
    durationMs: 600000,
    updatedAtMs: DateTime.now().millisecondsSinceEpoch,
  );

  testWidgets('a movie watched halfway offers to resume it', (tester) async {
    await pumpMovie(tester, progress: [movieProgress(positionMs: 300000)]);

    expect(find.text('Reanudar'), findsOneWidget);
    expect(find.text('Reproducir'), findsNothing);
  });

  testWidgets('a movie never started offers to play it', (tester) async {
    await pumpMovie(tester);

    expect(find.text('Reproducir'), findsOneWidget);
    expect(find.text('Reanudar'), findsNothing);
  });

  testWidgets('a finished movie offers to play it again', (tester) async {
    await pumpMovie(tester, progress: [movieProgress(positionMs: 590000)]);

    expect(find.text('Reproducir'), findsOneWidget);
    expect(find.text('Reanudar'), findsNothing);
  });

  testWidgets('the button changes after watching part of the movie', (
    tester,
  ) async {
    await pumpMovie(tester);
    expect(find.text('Reproducir'), findsOneWidget);

    // What the player does when it leaves: save, then refresh.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MovieDetailScreen)),
    );
    await container
        .read(progressRepositoryProvider)
        .save(movieProgress(positionMs: 300000));
    container.invalidate(continueWatchingProvider);
    await tester.pumpAndSettle();

    expect(find.text('Reanudar'), findsOneWidget);
  });
}
