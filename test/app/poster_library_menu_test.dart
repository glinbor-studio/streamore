import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/app/poster_library_menu.dart';
import 'package:streamora/features/library/data/prefs_library_repository.dart';
import 'package:streamora/features/library/domain/library_item.dart';

void main() {
  late String? blob;
  late PrefsLibraryRepository repo;

  setUp(() {
    blob = null;
    repo = PrefsLibraryRepository(
      reader: () async => blob,
      writer: (value) async => blob = value,
    );
  });

  Future<void> pumpMenuButton(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [libraryRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => showPosterLibraryMenu(
                  context,
                  ref,
                  kind: LibraryKind.movie,
                  id: 7,
                  title: 'Sintel',
                ),
                child: const Text('menu'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.text('menu'));
    await tester.pumpAndSettle();
  }

  testWidgets('a title not in My list can be added, and undone', (
    tester,
  ) async {
    await pumpMenuButton(tester);
    await openMenu(tester);

    expect(find.text('Sintel'), findsOneWidget);
    await tester.tap(find.byKey(const Key('poster-menu-add-movies')));
    await tester.pumpAndSettle();

    var items = await repo.all();
    expect(items.single.key, 'movie:7');
    expect(items.single.folderId, LibraryFolder.defaultId(LibraryKind.movie));
    expect(find.text('Añadido a Mi lista'), findsOneWidget);

    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    items = await repo.all();
    expect(items, isEmpty);
  });

  testWidgets('with several folders it asks where to save', (tester) async {
    await repo.createFolder(const LibraryFolder(id: 'fav', name: 'Favoritas'));
    await pumpMenuButton(tester);
    await openMenu(tester);

    expect(find.text('Guardar en «Películas»'), findsOneWidget);
    expect(find.text('Guardar en «Favoritas»'), findsOneWidget);
    await tester.tap(find.byKey(const Key('poster-menu-add-fav')));
    await tester.pumpAndSettle();

    expect((await repo.all()).single.folderId, 'fav');
  });

  testWidgets('a saved title can be moved or removed', (tester) async {
    await repo.createFolder(const LibraryFolder(id: 'fav', name: 'Favoritas'));
    await repo.add(
      const LibraryItem(
        key: 'movie:7',
        kind: LibraryKind.movie,
        id: 7,
        folderId: 'movies',
        addedAtMs: 1,
      ),
    );
    await pumpMenuButton(tester);
    await openMenu(tester);

    expect(find.text('Mover a «Favoritas»'), findsOneWidget);
    expect(find.text('Mover a «Películas»'), findsNothing);
    await tester.tap(find.byKey(const Key('poster-menu-move-fav')));
    await tester.pumpAndSettle();
    expect((await repo.all()).single.folderId, 'fav');

    await openMenu(tester);
    await tester.tap(find.byKey(const Key('poster-menu-remove')));
    await tester.pumpAndSettle();
    expect(await repo.all(), isEmpty);
    expect(find.text('Quitado de Mi lista'), findsOneWidget);
  });
}
