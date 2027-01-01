import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/continue_watching.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/movies_screen.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/shared/widgets/cards.dart';

WatchProgress _movieProgress() => WatchProgress(
  key: 'movie:1',
  kind: PlaybackKind.movie,
  id: 1,
  title: 'Big Buck Bunny',
  positionMs: 60000,
  durationMs: 600000,
  updatedAtMs: DateTime.now().millisecondsSinceEpoch,
);

DemoCatalogRepository _demo() => DemoCatalogRepository(
  () async => File('assets/demo/demo.json').readAsStringSync(),
);

void main() {
  group('continueEpisodeSubtitle', () {
    test('keeps only the season and episode code', () {
      expect(
        continueEpisodeSubtitle('T1 E2 · Percy Jackson y los dioses'),
        'T1 E2',
      );
    });

    test('leaves other text untouched', () {
      expect(continueEpisodeSubtitle('Reanudar'), 'Reanudar');
      expect(continueEpisodeSubtitle(null), isNull);
    });
  });

  testWidgets('the remove button has a 48 px touch target', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PosterCard(title: 'A', onTap: () {}, onRemove: () {}),
        ),
      ),
    );

    final size = tester.getSize(find.byKey(const Key('continue-remove')));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  });

  testWidgets('a tiny progress is still drawn as a visible bar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PosterCard(title: 'A', onTap: () {}, progress: 0.01),
        ),
      ),
    );

    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, greaterThanOrEqualTo(0.04));
    expect(bar.minHeight, greaterThanOrEqualTo(6));
  });

  testWidgets('cards show clean titles, without quality tags or year', (
    tester,
  ) async {
    var blob = jsonEncode([_movieProgress().toJson()]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          progressRepositoryProvider.overrideWithValue(
            PrefsProgressRepository(
              reader: () async => blob,
              writer: (value) async => blob = value,
            ),
          ),
          catalogRepositoryProvider.overrideWithValue(_demo()),
          moviesProvider.overrideWith(
            (ref) async => [Movie(id: 1, title: '[4K] Big Buck Bunny (2008)')],
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: ContinueWatchingSection(kind: PlaybackKind.movie),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Big Buck Bunny'), findsWidgets);
    expect(find.textContaining('[4K]'), findsNothing);
  });

  testWidgets('removing a card can be undone', (tester) async {
    var blob = jsonEncode([_movieProgress().toJson()]);
    final repository = PrefsProgressRepository(
      reader: () async => blob,
      writer: (value) async => blob = value,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          progressRepositoryProvider.overrideWithValue(repository),
          catalogRepositoryProvider.overrideWithValue(_demo()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: ContinueWatchingSection(kind: PlaybackKind.movie),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('continue-remove')));
    await tester.pumpAndSettle();

    expect(await repository.all(), isEmpty);
    expect(find.text('Deshacer'), findsOneWidget);

    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();

    expect(await repository.all(), hasLength(1));
    expect(find.text('Reanudar'), findsOneWidget);
  });

  testWidgets('the row is hidden while a category filter is active', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [catalogRepositoryProvider.overrideWithValue(_demo())],
        child: const MaterialApp(
          home: Scaffold(
            body: MoviesScreen(continueWatching: Text('FILA-SEGUIR')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('FILA-SEGUIR'), findsOneWidget);

    await tester.tap(find.byKey(const Key('category-picker')));
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(of: find.byType(GridView), matching: find.byType(InkWell))
          .at(1),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('category-clear')), findsOneWidget);
    expect(find.text('FILA-SEGUIR'), findsNothing);
  });
}
