import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/app/library_screen.dart';
import 'package:streamora/app/library_widgets.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/downloads/domain/download_item.dart';
import 'package:streamora/features/library/data/prefs_library_view_repository.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/library/domain/library_repository.dart';
import 'package:streamora/features/library/domain/library_sort.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/selector_tile.dart';

import 'download_fakes.dart';

class _Repo implements LibraryRepository {
  final List<LibraryFolder> _folders = [
    LibraryFolder.defaultFor(LibraryKind.movie),
    LibraryFolder.defaultFor(LibraryKind.series),
  ];
  final List<LibraryItem> _items = [];
  final Map<String, LibrarySort> _sorts = {};

  /// Makes every write throw.
  bool failWrites = false;

  /// Makes the next reads throw (then clears itself).
  int failReads = 0;

  void _write() {
    if (failWrites) throw StateError('disk full');
  }

  @override
  Future<List<LibraryItem>> all() async {
    if (failReads > 0) {
      failReads--;
      throw StateError('unreadable');
    }
    return List.unmodifiable(_items);
  }

  @override
  Future<List<LibraryFolder>> folders() async => List.unmodifiable(_folders);

  @override
  Future<bool> contains(String key) async =>
      _items.any((item) => item.key == key);

  @override
  Future<void> add(LibraryItem item) async {
    _write();
    _items
      ..removeWhere((i) => i.key == item.key)
      ..add(item);
  }

  @override
  Future<void> remove(String key) async {
    _write();
    _items.removeWhere((item) => item.key == key);
  }

  @override
  Future<void> move(String key, String folderId) async {
    _write();
    final i = _items.indexWhere((item) => item.key == key);
    if (i < 0) return;
    final old = _items[i];
    _items[i] = LibraryItem(
      key: old.key,
      kind: old.kind,
      id: old.id,
      folderId: folderId,
      addedAtMs: old.addedAtMs,
    );
  }

  @override
  Future<void> createFolder(LibraryFolder folder) async {
    _write();
    _folders.add(folder);
  }

  @override
  Future<void> deleteFolder(String folderId) async {
    _write();
    _folders.removeWhere((folder) => folder.id == folderId);
    _sorts.remove(folderId);
    for (var i = 0; i < _items.length; i++) {
      final old = _items[i];
      if (old.folderId == folderId) {
        _items[i] = LibraryItem(
          key: old.key,
          kind: old.kind,
          id: old.id,
          folderId: LibraryFolder.defaultId(old.kind),
          addedAtMs: old.addedAtMs,
        );
      }
    }
  }

  @override
  Future<void> renameFolder(String folderId, String name) async {
    _write();
    final i = _folders.indexWhere((f) => f.id == folderId);
    if (i < 0 || _folders[i].isDefault || name.trim().isEmpty) return;
    _folders[i] = LibraryFolder(id: folderId, name: name.trim());
  }

  @override
  Future<void> moveFolder(String folderId, int delta) async {
    _write();
    final from = _folders.indexWhere((f) => f.id == folderId);
    final to = from + delta;
    if (from < 2 || to < 2 || to >= _folders.length) return;
    _folders.insert(to, _folders.removeAt(from));
  }

  @override
  Future<Map<String, LibrarySort>> sorts() async => Map.of(_sorts);

  @override
  Future<void> setSort(String folderId, LibrarySort sort) async {
    _write();
    if (sort == LibrarySort.recent) {
      _sorts.remove(folderId);
    } else {
      _sorts[folderId] = sort;
    }
  }

  @override
  Future<void> clear() async {
    _folders
      ..clear()
      ..add(LibraryFolder.defaultFor(LibraryKind.movie))
      ..add(LibraryFolder.defaultFor(LibraryKind.series));
    _items.clear();
    _sorts.clear();
  }
}

// Demo catalog: 1 Big Buck Bunny (2008), 2 Sintel (2010),
// 3 Elephants Dream (2006).
LibraryItem _movie(int id, String folderId, int addedAtMs) => LibraryItem(
  key: LibraryItem.keyFor(LibraryKind.movie, id),
  kind: LibraryKind.movie,
  id: id,
  folderId: folderId,
  addedAtMs: addedAtMs,
);

/// View preference kept in memory, shared by every screen built with it.
PrefsLibraryViewRepository _memoryViewRepo() {
  String? blob;
  return PrefsLibraryViewRepository(
    reader: () async => blob,
    writer: (value) async => blob = value,
  );
}

void main() {
  final demo = DemoCatalogRepository(
    () => Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
  );

  Future<_Repo> pumpLibrary(
    WidgetTester tester, {
    List<String> folderIds = const [],
    List<LibraryItem> items = const [],
    Map<String, LibrarySort> sorts = const {},
    ValueChanged<LibraryKind>? onExplore,
    _Repo? repo,
    Size? size,
    FakeDownloads? downloads,
    PrefsLibraryViewRepository? viewRepo,
  }) async {
    if (size != null) {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    final r = repo ?? _Repo();
    for (final id in folderIds) {
      await r.createFolder(LibraryFolder(id: id, name: 'Folder $id'));
    }
    for (final item in items) {
      await r.add(item);
    }
    for (final entry in sorts.entries) {
      await r.setSort(entry.key, entry.value);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryRepositoryProvider.overrideWithValue(r),
          libraryViewRepositoryProvider.overrideWithValue(
            viewRepo ?? _memoryViewRepo(),
          ),
          catalogRepositoryProvider.overrideWithValue(demo),
          downloadManagerProvider.overrideWithValue(
            (downloads ?? FakeDownloads()).manager,
          ),
        ],
        child: MaterialApp(
          home: Scaffold(body: LibraryScreen(onExplore: onExplore)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return r;
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester, String folderId) =>
      tapKey(tester, 'library-folder-menu-$folderId');

  Future<void> createFolder(WidgetTester tester, String name) async {
    await tapKey(tester, 'library-new-folder');
    await tester.enterText(find.byKey(const Key('library-folder-name')), name);
    await tester.pump();
  }

  List<String> posterTitles(WidgetTester tester) => [
    for (final card in tester.widgetList<PosterCard>(find.byType(PosterCard)))
      card.title,
  ];

  group('downloads folder', () {
    testWidgets('sits after Películas and Series with its own counter', (
      tester,
    ) async {
      await pumpLibrary(tester, folderIds: ['a'], size: const Size(400, 900));

      final order = [
        for (final key in [
          'library-folder-movies',
          'library-folder-series',
          'library-folder-downloads',
          'library-folder-a',
        ])
          tester.getTopLeft(find.byKey(Key(key))).dy,
      ];
      expect(order, [...order]..sort());
      expect(find.text('Descargas'), findsOneWidget);
      expect(find.text('Sin descargas'), findsOneWidget);
    });

    testWidgets('counts what is downloaded', (tester) async {
      final fake = FakeDownloads();
      await fake.manager.init();
      await fake.manager.enqueue(
        const DownloadItem(
          kind: PlaybackKind.movie,
          id: 1,
          title: 'Sintel',
          extension: 'mp4',
        ),
      );
      await tester.pump();
      fake.engine.gates.single.complete();
      await tester.pump();
      await pumpLibrary(tester, downloads: fake, size: const Size(400, 900));

      expect(find.text('1 descarga'), findsOneWidget);
    });

    testWidgets('the title starts where the folders start', (tester) async {
      for (final width in [400.0, 1280.0]) {
        await pumpLibrary(tester, size: Size(width, 900));
        expect(
          tester.getTopLeft(find.text('Mi lista')).dx,
          tester.getTopLeft(find.byType(FolderMosaic).first).dx,
        );
      }
    });

    testWidgets('the Descargas folder shows the covers it holds', (
      tester,
    ) async {
      final fake = FakeDownloads();
      await fake.manager.init();
      await fake.manager.enqueue(
        const DownloadItem(
          kind: PlaybackKind.movie,
          id: 1,
          title: 'Sintel',
          extension: 'mp4',
          coverUrl: 'https://img/sintel.jpg',
        ),
      );
      await tester.pump();
      fake.engine.gates.single.complete();
      await tester.pump();
      await pumpLibrary(tester, downloads: fake, size: const Size(400, 900));

      final mosaic = tester.widget<FolderMosaic>(
        find.descendant(
          of: find.byKey(const Key('library-folder-downloads')),
          matching: find.byType(FolderMosaic),
        ),
      );
      expect(
        mosaic.covers.single.imageUrl,
        Uri.file('/dl/movie_1.cover').toString(),
      );
    });

    testWidgets('opens the list of downloads and goes back', (tester) async {
      await pumpLibrary(tester, size: const Size(400, 900));

      await tapKey(tester, 'library-folder-downloads');
      expect(find.text('Aún no has descargado nada.'), findsOneWidget);
      expect(find.byKey(const Key('library-folder-movies')), findsNothing);

      await tapKey(tester, 'library-back');
      expect(find.byKey(const Key('library-folder-downloads')), findsOneWidget);
    });

    testWidgets('the system back button also leaves the downloads', (
      tester,
    ) async {
      await pumpLibrary(tester, size: const Size(400, 900));
      await tapKey(tester, 'library-folder-downloads');

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('library-folder-downloads')), findsOneWidget);
    });

    testWidgets('it cannot be renamed or deleted: no folder menu', (
      tester,
    ) async {
      await pumpLibrary(tester, size: const Size(400, 900));
      expect(
        find.byKey(const Key('library-folder-menu-downloads')),
        findsNothing,
      );
    });

    testWidgets('also works as a tile on a wide window', (tester) async {
      await pumpLibrary(tester, size: const Size(1280, 800));
      await tapKey(tester, 'library-folder-downloads');
      expect(find.text('Aún no has descargado nada.'), findsOneWidget);
    });
  });

  group('list view size', () {
    Future<void> pumpList(WidgetTester tester, Size size) async {
      final view = _memoryViewRepo();
      await view.save(grid: false);
      await pumpLibrary(tester, size: size, viewRepo: view);
    }

    Size cover(WidgetTester tester) => tester.getSize(
      find.descendant(
        of: find.byKey(const Key('library-folder-movies')),
        matching: find.byType(FolderMosaic),
      ),
    );

    testWidgets('grows on a wide screen and stops stretching', (tester) async {
      await pumpList(tester, const Size(1280, 800));

      // Seen from the sofa, 64 px covers and a row across the whole
      // screen were too small and too empty.
      expect(cover(tester).width, greaterThanOrEqualTo(90));
      expect(
        tester.getSize(find.byKey(const Key('library-folder-movies'))).width,
        lessThanOrEqualTo(780),
      );
    });

    testWidgets('keeps its compact size on a phone', (tester) async {
      await pumpList(tester, const Size(400, 900));

      expect(cover(tester).width, 64);
    });
  });

  group('folder icons', () {
    for (final size in const [Size(400, 900), Size(1280, 800)]) {
      testWidgets(
        'each folder has an icon beside its name at ${size.width.toInt()}',
        (tester) async {
          await pumpLibrary(tester, folderIds: ['a'], size: size);

          Finder icon(String id, IconData data) => find.descendant(
            of: find.byKey(Key('library-folder-$id')),
            matching: find.byIcon(data),
          );
          expect(icon('movies', Icons.movie_outlined), findsWidgets);
          expect(icon('series', AppIcons.series), findsWidgets);
          expect(icon('downloads', Icons.download_outlined), findsWidgets);
          expect(icon('a', Icons.folder_outlined), findsWidgets);
          // The pin is gone: the icon already says what each folder is.
          expect(find.byIcon(Icons.push_pin), findsNothing);
        },
      );
    }

    testWidgets('the icon sits on the same line as the name', (tester) async {
      await pumpLibrary(tester, size: const Size(400, 900));

      final name = tester.getCenter(
        find.descendant(
          of: find.byKey(const Key('library-folder-movies')),
          matching: find.text('Películas'),
        ),
      );
      final icon = tester.getCenter(
        find.byKey(const Key('library-folder-icon-movies')),
      );
      expect((icon.dy - name.dy).abs(), lessThan(6));
      expect(icon.dx, lessThan(name.dx));
    });
  });

  group('folder list', () {
    testWidgets('shows a counter per folder and a summary', (tester) async {
      await pumpLibrary(
        tester,
        folderIds: ['a'],
        items: [_movie(1, 'movies', 1), _movie(2, 'a', 2)],
      );

      expect(find.text('2 títulos · 3 carpetas'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('library-folder-movies')),
          matching: find.text('1 título'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('library-folder-series')),
          matching: find.text('Vacía'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('does not show the sort order of a folder', (tester) async {
      await pumpLibrary(
        tester,
        folderIds: ['a'],
        items: [_movie(1, 'a', 1)],
        sorts: {'a': LibrarySort.yearAsc},
      );

      expect(find.textContaining('antiguos primero'), findsNothing);
    });

    testWidgets('the view toggle switches between rows and tiles', (
      tester,
    ) async {
      await pumpLibrary(tester, size: const Size(400, 800));
      expect(find.byType(FolderRow), findsNWidgets(3));
      expect(find.byType(FolderTile), findsNothing);

      await tapKey(tester, 'library-view-toggle');
      expect(find.byType(FolderTile), findsNWidgets(3));
      expect(find.byType(FolderRow), findsNothing);

      await tapKey(tester, 'library-view-toggle');
      expect(find.byType(FolderRow), findsNWidgets(3));
    });

    testWidgets('the tile menu button matches the poster remove button', (
      tester,
    ) async {
      await pumpLibrary(tester, size: const Size(1280, 800));

      final button = find.byKey(const Key('library-folder-menu-movies'));
      expect(button, findsOneWidget);
      expect(
        find.descendant(of: button, matching: find.byType(IconButton)),
        findsNothing,
      );
      final dot = tester.widget<DecoratedBox>(
        find.descendant(of: button, matching: find.byType(DecoratedBox)),
      );
      expect(
        (dot.decoration as BoxDecoration).color,
        Colors.black.withValues(alpha: 0.72),
      );
    });

    testWidgets('wide windows start with tiles', (tester) async {
      await pumpLibrary(tester, size: const Size(1280, 800));
      expect(find.byType(FolderTile), findsNWidgets(3));
    });

    testWidgets('the chosen grid is kept after restarting the app', (
      tester,
    ) async {
      final view = _memoryViewRepo();
      await pumpLibrary(tester, size: const Size(400, 800), viewRepo: view);
      await tapKey(tester, 'library-view-toggle');
      expect(find.byType(FolderTile), findsNWidgets(3));

      // A new ProviderScope stands for a fresh start of the app.
      await tester.pumpWidget(const SizedBox());
      await pumpLibrary(tester, size: const Size(400, 800), viewRepo: view);

      expect(find.byType(FolderTile), findsNWidgets(3));
      expect(find.byType(FolderRow), findsNothing);
      expect(find.byTooltip('Ver como lista'), findsOneWidget);
    });

    testWidgets('the chosen list is kept after restarting the app', (
      tester,
    ) async {
      final view = _memoryViewRepo();
      await pumpLibrary(tester, size: const Size(1280, 800), viewRepo: view);
      await tapKey(tester, 'library-view-toggle');
      expect(find.byType(FolderRow), findsNWidgets(3));

      await tester.pumpWidget(const SizedBox());
      await pumpLibrary(tester, size: const Size(1280, 800), viewRepo: view);

      expect(find.byType(FolderRow), findsNWidgets(3));
      expect(find.byType(FolderTile), findsNothing);
      expect(find.byTooltip('Ver como cuadrícula'), findsOneWidget);
    });

    testWidgets('the chosen view is kept when coming back to the screen', (
      tester,
    ) async {
      await pumpLibrary(tester, size: const Size(400, 800));
      await tapKey(tester, 'library-view-toggle');
      final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));

      // Same ProviderScope, screen removed and built again.
      await tester.pumpWidget(
        ProviderScope(
          overrides: scope.overrides,
          child: const MaterialApp(home: SizedBox()),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: scope.overrides,
          child: const MaterialApp(home: Scaffold(body: LibraryScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FolderTile), findsNWidgets(3));
    });

    testWidgets('a cover follows the order of its folder', (tester) async {
      await pumpLibrary(
        tester,
        folderIds: ['a'],
        items: [_movie(1, 'a', 1), _movie(2, 'a', 2), _movie(3, 'a', 3)],
        sorts: {'a': LibrarySort.yearAsc},
      );

      final mosaic = tester.widget<FolderMosaic>(
        find.descendant(
          of: find.byKey(const Key('library-folder-a')),
          matching: find.byType(FolderMosaic),
        ),
      );
      expect(mosaic.covers.map((c) => c.title), [
        'Elephants Dream',
        'Big Buck Bunny',
        'Sintel',
      ]);
    });

    testWidgets('a failed read shows an error that can be retried', (
      tester,
    ) async {
      final repo = _Repo()..failReads = 1;
      await pumpLibrary(tester, repo: repo);

      expect(find.text('No se pudo cargar Mi lista.'), findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('No se pudo cargar Mi lista.'), findsNothing);
      expect(find.byKey(const Key('library-folder-movies')), findsOneWidget);
    });
  });

  group('creating folders', () {
    testWidgets('creates a folder and opens it', (tester) async {
      final repo = await pumpLibrary(tester);

      await createFolder(tester, 'Marvel');
      await tapKey(tester, 'library-folder-save');

      expect((await repo.folders()).last.name, 'Marvel');
      expect(find.text('Marvel'), findsOneWidget);
      expect(find.byKey(const Key('library-back')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an empty name cannot be saved', (tester) async {
      await pumpLibrary(tester);
      await tapKey(tester, 'library-new-folder');

      final save = tester.widget<FilledButton>(
        find.byKey(const Key('library-folder-save')),
      );
      expect(save.onPressed, isNull);
    });

    testWidgets('a repeated name is rejected, ignoring case', (tester) async {
      await pumpLibrary(tester);

      await createFolder(tester, 'películas');

      expect(
        find.text('Ya existe una carpeta con ese nombre.'),
        findsOneWidget,
      );
      final save = tester.widget<FilledButton>(
        find.byKey(const Key('library-folder-save')),
      );
      expect(save.onPressed, isNull);
    });

    testWidgets('the error is not squeezed by a character counter', (
      tester,
    ) async {
      await pumpLibrary(tester);

      await createFolder(tester, 'películas');

      expect(find.text('9/40'), findsNothing);
      final field = tester.widget<TextField>(
        find.byKey(const Key('library-folder-name')),
      );
      expect(field.decoration?.errorMaxLines, 2);
    });

    testWidgets('a failed write shows a notice and changes nothing', (
      tester,
    ) async {
      final repo = _Repo();
      await pumpLibrary(tester, repo: repo);
      repo.failWrites = true;

      await createFolder(tester, 'Marvel');
      await tapKey(tester, 'library-folder-save');

      expect(find.text('No se pudo crear la carpeta.'), findsOneWidget);
      expect((await repo.folders()).map((f) => f.id), ['movies', 'series']);
      expect(find.byKey(const Key('library-back')), findsNothing);
    });
  });

  group('folder menu', () {
    testWidgets('a custom folder can be renamed', (tester) async {
      final repo = await pumpLibrary(tester, folderIds: ['a']);

      await openMenu(tester, 'a');
      await tapKey(tester, 'library-folder-rename');
      await tester.enterText(
        find.byKey(const Key('library-folder-name')),
        'Cine',
      );
      await tester.pump();
      await tapKey(tester, 'library-folder-save');

      expect(find.text('Cine'), findsOneWidget);
      expect((await repo.folders()).last.name, 'Cine');
    });

    testWidgets('renaming keeps the same name valid', (tester) async {
      await pumpLibrary(tester, folderIds: ['a']);

      await openMenu(tester, 'a');
      await tapKey(tester, 'library-folder-rename');

      final save = tester.widget<FilledButton>(
        find.byKey(const Key('library-folder-save')),
      );
      expect(save.onPressed, isNotNull);
    });

    testWidgets('a custom folder moves up and down', (tester) async {
      final repo = await pumpLibrary(tester, folderIds: ['a', 'b']);

      await openMenu(tester, 'b');
      await tapKey(tester, 'library-folder-left');
      expect((await repo.folders()).map((f) => f.id), [
        'movies',
        'series',
        'b',
        'a',
      ]);

      await openMenu(tester, 'b');
      await tapKey(tester, 'library-folder-right');
      expect((await repo.folders()).map((f) => f.id), [
        'movies',
        'series',
        'a',
        'b',
      ]);
    });

    testWidgets('the first folder cannot go up nor the last go down', (
      tester,
    ) async {
      await pumpLibrary(tester, folderIds: ['a', 'b']);

      bool enabled(String key) =>
          tester.widget<SelectorTile>(find.byKey(Key(key))).enabled;

      await openMenu(tester, 'a');
      expect(enabled('library-folder-left'), isFalse);
      expect(enabled('library-folder-right'), isTrue);
      await tester.tapAt(const Offset(1, 1));
      await tester.pumpAndSettle();

      await openMenu(tester, 'b');
      expect(enabled('library-folder-left'), isTrue);
      expect(enabled('library-folder-right'), isFalse);
    });

    testWidgets('right click on a folder opens its menu', (tester) async {
      await pumpLibrary(tester);

      await tester.tap(
        find.byKey(const Key('library-folder-movies')),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('library-folder-sort')), findsOneWidget);
    });

    testWidgets('right click on a folder in the list opens its menu', (
      tester,
    ) async {
      await pumpLibrary(tester, size: const Size(400, 800));
      expect(find.byType(FolderRow), findsWidgets);

      await tester.tap(
        find.byKey(const Key('library-folder-movies')),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('library-folder-sort')), findsOneWidget);
    });

    testWidgets('built-in folders can only be sorted', (tester) async {
      await pumpLibrary(tester);

      await openMenu(tester, 'movies');

      expect(find.byKey(const Key('library-folder-sort')), findsOneWidget);
      expect(find.byKey(const Key('library-folder-rename')), findsNothing);
      expect(find.byKey(const Key('library-folder-delete')), findsNothing);
    });

    testWidgets('deleting asks first and says where the titles go', (
      tester,
    ) async {
      final repo = await pumpLibrary(
        tester,
        folderIds: ['a'],
        items: [_movie(1, 'a', 1), _movie(2, 'a', 2)],
      );

      await openMenu(tester, 'a');
      await tapKey(tester, 'library-folder-delete');

      expect(find.text('¿Eliminar «Folder a»?'), findsOneWidget);
      expect(
        find.text('Los 2 títulos volverán a Películas o Series.'),
        findsOneWidget,
      );
      expect((await repo.folders()).length, 3);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect((await repo.folders()).length, 3);

      await openMenu(tester, 'a');
      await tapKey(tester, 'library-folder-delete');
      await tapKey(tester, 'library-delete-confirm');

      expect((await repo.folders()).map((f) => f.id), ['movies', 'series']);
      expect((await repo.all()).every((i) => i.folderId == 'movies'), isTrue);
    });

    testWidgets('the delete button is red', (tester) async {
      await pumpLibrary(tester, folderIds: ['a']);

      await openMenu(tester, 'a');
      await tapKey(tester, 'library-folder-delete');

      final confirm = tester.widget<FilledButton>(
        find.byKey(const Key('library-delete-confirm')),
      );
      expect(confirm.style?.backgroundColor?.resolve({}), AppColors.live);
      expect(confirm.style?.foregroundColor?.resolve({}), AppColors.onFill);
    });

    testWidgets('a failed delete shows a notice', (tester) async {
      final repo = await pumpLibrary(tester, folderIds: ['a']);
      repo.failWrites = true;

      await openMenu(tester, 'a');
      await tapKey(tester, 'library-folder-delete');
      await tapKey(tester, 'library-delete-confirm');

      expect(find.text('No se pudo eliminar la carpeta.'), findsOneWidget);
      expect((await repo.folders()).length, 3);
    });
  });

  group('inside a folder', () {
    final saga = [_movie(1, 'a', 1), _movie(2, 'a', 2), _movie(3, 'a', 3)];

    testWidgets('lists titles newest saved first by default', (tester) async {
      await pumpLibrary(tester, folderIds: ['a'], items: saga);
      await tapKey(tester, 'library-folder-a');

      expect(posterTitles(tester), [
        'Elephants Dream',
        'Sintel',
        'Big Buck Bunny',
      ]);
    });

    testWidgets('sorting by year shows the oldest first with the year', (
      tester,
    ) async {
      final repo = await pumpLibrary(tester, folderIds: ['a'], items: saga);
      await tapKey(tester, 'library-folder-a');

      await tapKey(tester, 'library-sort');
      await tapKey(tester, 'library-sort-yearAsc');

      expect(posterTitles(tester), [
        'Elephants Dream',
        'Big Buck Bunny',
        'Sintel',
      ]);
      expect(find.text('2006 · Película'), findsOneWidget);
      expect((await repo.sorts())['a'], LibrarySort.yearAsc);
    });

    testWidgets('sorting by year, newest first', (tester) async {
      await pumpLibrary(tester, folderIds: ['a'], items: saga);
      await tapKey(tester, 'library-folder-a');

      await tapKey(tester, 'library-sort');
      await tapKey(tester, 'library-sort-yearDesc');

      expect(posterTitles(tester), [
        'Sintel',
        'Big Buck Bunny',
        'Elephants Dream',
      ]);
    });

    testWidgets('sorting by title', (tester) async {
      await pumpLibrary(tester, folderIds: ['a'], items: saga);
      await tapKey(tester, 'library-folder-a');

      await tapKey(tester, 'library-sort');
      await tapKey(tester, 'library-sort-title');

      expect(posterTitles(tester), [
        'Big Buck Bunny',
        'Elephants Dream',
        'Sintel',
      ]);
    });

    testWidgets('a remembered order is applied when opening the folder', (
      tester,
    ) async {
      await pumpLibrary(
        tester,
        folderIds: ['a'],
        items: saga,
        sorts: {'a': LibrarySort.yearAsc},
      );
      await tapKey(tester, 'library-folder-a');

      expect(posterTitles(tester).first, 'Elephants Dream');
      expect(find.textContaining('Año, antiguos primero'), findsOneWidget);
    });

    testWidgets('a failed sort write shows a notice', (tester) async {
      final repo = await pumpLibrary(tester, folderIds: ['a'], items: saga);
      await tapKey(tester, 'library-folder-a');
      repo.failWrites = true;

      await tapKey(tester, 'library-sort');
      await tapKey(tester, 'library-sort-title');

      expect(find.text('No se pudo guardar el orden.'), findsOneWidget);
    });

    testWidgets('the back button returns to the list of folders', (
      tester,
    ) async {
      await pumpLibrary(tester, folderIds: ['a'], items: saga);
      await tapKey(tester, 'library-folder-a');
      expect(find.byKey(const Key('library-back')), findsOneWidget);

      await tapKey(tester, 'library-back');

      expect(find.byKey(const Key('library-back')), findsNothing);
      expect(find.byKey(const Key('library-folder-a')), findsOneWidget);
    });

    testWidgets('the system back button also returns to the list', (
      tester,
    ) async {
      await pumpLibrary(tester, folderIds: ['a'], items: saga);
      await tapKey(tester, 'library-folder-a');

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('library-back')), findsNothing);
      expect(find.byKey(const Key('library-folder-a')), findsOneWidget);
    });

    testWidgets('deleting the open folder returns to the list', (tester) async {
      await pumpLibrary(tester, folderIds: ['a'], items: saga);
      await tapKey(tester, 'library-folder-a');

      await tapKey(tester, 'library-folder-menu');
      await tapKey(tester, 'library-folder-delete');
      await tapKey(tester, 'library-delete-confirm');

      expect(find.byKey(const Key('library-back')), findsNothing);
      expect(find.byKey(const Key('library-folder-a')), findsNothing);
    });
  });

  group('titles', () {
    testWidgets('removing a title can be undone', (tester) async {
      final item = _movie(1, LibraryFolder.movies, 1);
      final repo = await pumpLibrary(tester, items: [item]);
      await tapKey(tester, 'library-folder-movies');

      await tapKey(tester, 'library-remove-${item.key}');

      expect(await repo.contains(item.key), isFalse);
      expect(find.text('Quitado de Mi lista'), findsOneWidget);

      await tester.tap(find.text('Deshacer'));
      await tester.pumpAndSettle();

      expect(await repo.contains(item.key), isTrue);
      expect(find.byKey(Key('library-remove-${item.key}')), findsOneWidget);
    });

    testWidgets('a failed removal shows a notice and keeps the title', (
      tester,
    ) async {
      final item = _movie(1, LibraryFolder.movies, 1);
      final repo = await pumpLibrary(tester, items: [item]);
      await tapKey(tester, 'library-folder-movies');
      repo.failWrites = true;

      await tapKey(tester, 'library-remove-${item.key}');

      expect(find.text('No se pudo quitar el título.'), findsOneWidget);
      expect(await repo.contains(item.key), isTrue);
    });

    testWidgets('a title moves to another folder with a long press', (
      tester,
    ) async {
      final item = _movie(1, LibraryFolder.movies, 1);
      final repo = await pumpLibrary(tester, folderIds: ['a'], items: [item]);
      await tapKey(tester, 'library-folder-movies');

      await tester.longPress(find.byType(PosterCard));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('library-move-series')), findsNothing);
      expect(find.byKey(const Key('library-move-movies')), findsNothing);
      await tapKey(tester, 'library-move-a');

      expect(
        (await repo.all()).firstWhere((i) => i.key == item.key).folderId,
        'a',
      );
      expect(find.byType(PosterCard), findsNothing);
    });

    testWidgets('the long press menu can also remove the title', (
      tester,
    ) async {
      final item = _movie(1, LibraryFolder.movies, 1);
      final repo = await pumpLibrary(tester, items: [item]);
      await tapKey(tester, 'library-folder-movies');

      await tester.longPress(find.byType(PosterCard));
      await tester.pumpAndSettle();
      await tapKey(tester, 'library-item-remove');

      expect(await repo.contains(item.key), isFalse);
      expect(find.text('Deshacer'), findsOneWidget);
    });

    testWidgets('the remove button stays visible with a mouse connected', (
      tester,
    ) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(1, 1));
      addTearDown(mouse.removePointer);
      final item = _movie(1, LibraryFolder.movies, 1);
      await pumpLibrary(tester, items: [item]);
      await tapKey(tester, 'library-folder-movies');

      expect(find.byKey(Key('library-remove-${item.key}')), findsOneWidget);
      expect(find.byType(AnimatedOpacity), findsNothing);
    });

    testWidgets('the remove button sits inside the poster', (tester) async {
      final item = _movie(1, LibraryFolder.movies, 1);
      await pumpLibrary(tester, items: [item]);
      await tapKey(tester, 'library-folder-movies');

      final button = tester.getRect(
        find.byKey(Key('library-remove-${item.key}')),
      );
      final poster = tester.getRect(find.byType(PosterCard));

      expect(poster.contains(button.topLeft), isTrue);
      expect(poster.contains(button.bottomRight - const Offset(1, 1)), isTrue);
    });
  });

  group('empty folders', () {
    testWidgets('offer to explore titles', (tester) async {
      LibraryKind? explored;
      await pumpLibrary(tester, onExplore: (kind) => explored = kind);
      await tapKey(tester, 'library-folder-movies');

      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
      await tester.tap(find.text('Explorar películas'));
      expect(explored, LibraryKind.movie);

      await tapKey(tester, 'library-back');
      await tapKey(tester, 'library-folder-series');
      await tester.tap(find.text('Explorar series'));
      expect(explored, LibraryKind.series);
    });

    testWidgets('a custom folder offers both movies and series', (
      tester,
    ) async {
      LibraryKind? explored;
      await pumpLibrary(
        tester,
        folderIds: ['a'],
        onExplore: (kind) => explored = kind,
      );
      await tapKey(tester, 'library-folder-a');

      await tester.tap(find.text('Explorar series'));
      expect(explored, LibraryKind.series);
      await tester.tap(find.text('Explorar películas'));
      expect(explored, LibraryKind.movie);
    });

    testWidgets('built-in folders offer only their own kind', (tester) async {
      await pumpLibrary(tester, onExplore: (_) {});
      await tapKey(tester, 'library-folder-movies');

      expect(find.text('Explorar películas'), findsOneWidget);
      expect(find.text('Explorar series'), findsNothing);
    });
  });
}
