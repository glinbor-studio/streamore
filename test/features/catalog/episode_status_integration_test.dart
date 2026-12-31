import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/episode_status.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/app/watched.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/series_detail_screen.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/library/domain/library_repository.dart';
import 'package:streamora/features/library/domain/library_sort.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/domain/progress_repository.dart';
import 'package:streamora/features/player/domain/watched_repository.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/detail_parts.dart';

class _Watched implements WatchedRepository {
  new(this.keys);

  final Set<String> keys;

  @override
  Future<Set<String>> all() async => keys;

  @override
  Future<bool> isWatched(String key) async => keys.contains(key);

  @override
  Future<void> setWatched(String key, bool watched) async {
    if (watched) {
      keys.add(key);
    } else {
      keys.remove(key);
    }
  }

  @override
  Future<void> clear() async => keys.clear();
}

class _Progress implements ProgressRepository {
  new(this.entries);

  final List<WatchProgress> entries;

  @override
  Future<List<WatchProgress>> all() async => entries;

  @override
  Future<WatchProgress?> get(String key) async {
    for (final entry in entries) {
      if (entry.key == key) return entry;
    }
    return null;
  }

  @override
  Future<void> save(WatchProgress progress) async {
    entries.removeWhere((e) => e.key == progress.key);
    entries.insert(0, progress);
  }

  @override
  Future<void> remove(String key) async =>
      entries.removeWhere((e) => e.key == key);

  @override
  Future<void> clear() async => entries.clear();
}

class _Library implements LibraryRepository {
  @override
  Future<List<LibraryItem>> all() async => const [];

  @override
  Future<List<LibraryFolder>> folders() async => [
    LibraryFolder.defaultFor(LibraryKind.movie),
    LibraryFolder.defaultFor(LibraryKind.series),
  ];

  @override
  Future<bool> contains(String key) async => false;

  @override
  Future<void> add(LibraryItem item) async {}

  @override
  Future<void> remove(String key) async {}

  @override
  Future<void> move(String key, String folderId) async {}

  @override
  Future<void> createFolder(LibraryFolder folder) async {}

  @override
  Future<void> deleteFolder(String folderId) async {}

  @override
  Future<void> renameFolder(String folderId, String name) async {}

  @override
  Future<void> moveFolder(String folderId, int delta) async {}

  @override
  Future<Map<String, LibrarySort>> sorts() async => const {};

  @override
  Future<void> setSort(String folderId, LibrarySort sort) async {}

  @override
  Future<void> clear() async {}
}

WatchProgress _progress({
  required String key,
  required int id,
  required int positionMs,
}) => WatchProgress(
  key: key,
  kind: PlaybackKind.episode,
  id: id,
  title: 'In progress',
  positionMs: positionMs,
  durationMs: 1_000_000,
  updatedAtMs: 1,
);

void _tallScreen(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(1000, 2600)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('series detail shares the movie detail polish', (tester) async {
    _tallScreen(tester);
    final series = Series(id: 5, title: 'Trinity', genre: 'Drama / Crimen');
    final detail = SeriesDetail(
      series: series,
      episodesBySeason: const {
        1: [
          Episode(
            id: 50,
            season: 1,
            number: 1,
            title: 'El buque',
            duration: '00:34:00',
          ),
        ],
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          seriesDetailProvider(series).overrideWith((ref) async => detail),
          progressRepositoryProvider.overrideWithValue(_Progress([])),
          watchedRepositoryProvider.overrideWithValue(_Watched({})),
          libraryRepositoryProvider.overrideWithValue(_Library()),
        ],
        child: MaterialApp(home: SeriesDetailScreen(series: series)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Drama'), findsOneWidget);
    expect(find.text('Crimen'), findsOneWidget);
    expect(find.textContaining(' / '), findsNothing);
    expect(find.text('34 min'), findsOneWidget);
    expect(find.text('00:34:00'), findsNothing);
    expect(find.byKey(const Key('detail-back')), findsOneWidget);

    // Everything under the title starts where the title does.
    final left = tester.getTopLeft(find.byType(DetailTitle)).dx;
    for (final finder in [
      find.textContaining('episodios vistos'),
      find.byType(ChoiceChip),
      find.byKey(const Key('episode-card-body')),
    ]) {
      expect(tester.getTopLeft(finder).dx, left);
    }
  });

  testWidgets('series detail derives three episode states from saved data', (
    tester,
  ) async {
    _tallScreen(tester);
    final repo = DemoCatalogRepository(
      () => Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
    );
    final series = (await repo.series()).first;
    final detail = await repo.seriesDetail(series);
    final episodes = detail.episodesBySeason[detail.seasons.first]!;
    expect(episodes.length, greaterThanOrEqualTo(3));

    final watching = episodes[0];
    final watched = episodes[1];
    final progressKey = 'episode:${watching.id}';
    final watchedKey = 'episode:${watched.id}';

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          catalogRepositoryProvider.overrideWithValue(repo),
          progressRepositoryProvider.overrideWithValue(
            _Progress([
              _progress(key: progressKey, id: watching.id, positionMs: 420_000),
            ]),
          ),
          watchedRepositoryProvider.overrideWithValue(_Watched({watchedKey})),
          libraryRepositoryProvider.overrideWithValue(_Library()),
        ],
        child: MaterialApp(home: SeriesDetailScreen(series: series)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(EpisodeCard), findsWidgets);
    expect(find.text('En progreso'), findsOneWidget);
    expect(find.text('Visto'), findsOneWidget);
    expect(find.text('No visto'), findsNothing);
    expect(find.textContaining('Continuar'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('episode progress provider exposes only continuable entries', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        progressRepositoryProvider.overrideWithValue(
          PrefsProgressRepository(
            reader: () => Future.syncValue(
              jsonEncode([
                _progress(
                  key: 'episode:1',
                  id: 1,
                  positionMs: 420_000,
                ).toJson(),
                _progress(
                  key: 'episode:2',
                  id: 2,
                  positionMs: 990_000,
                ).toJson(),
                _progress(key: 'episode:3', id: 3, positionMs: 2_000).toJson(),
              ]),
            ),
            writer: (_) => Future.value(),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final progress = await container.read(episodeProgressProvider.future);
    expect(progress, {'episode:1': 0.42});
  });
}
