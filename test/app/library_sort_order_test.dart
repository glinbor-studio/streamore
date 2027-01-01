import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/app/library_sort_order.dart';
import 'package:streamora/features/catalog/domain/catalog_query.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/library/domain/library_sort.dart';

void main() {
  LibraryItem item(int id, int addedAtMs) => LibraryItem(
    key: 'movie:$id',
    kind: LibraryKind.movie,
    id: id,
    folderId: 'custom-1',
    addedAtMs: addedAtMs,
  );

  // 1 Prisoner (2004), 2 Chamber (2002), 3 Stone (2001), 4 Untitled (no year),
  // 5 Azkaban-like duplicate year with a title that sorts first.
  final items = [
    item(1, 50),
    item(2, 10),
    item(3, 30),
    item(4, 40),
    item(5, 20),
  ];
  const meta = <int, ({String title, String? year})>{
    1: (title: 'Prisoner', year: '2004'),
    2: (title: 'Chamber', year: '2002'),
    3: (title: 'Stone', year: '2001'),
    4: (title: 'Árbol', year: null),
    5: (title: 'Alpha', year: '2004'),
  };

  List<int> order(LibrarySort sort, [List<LibraryItem>? list]) => [
    for (final i in sortLibraryItems(list ?? items, sort, (i) => meta[i.id]))
      i.id,
  ];

  test('catalog titles are shown and sorted clean, keeping their year', () {
    // Folders showed «[4K] Title» and sorted it under the bracket.
    expect(libraryMeta('[4K] Zorro (1998)', null), (
      title: 'Zorro',
      year: '1998',
    ));
    expect(libraryMeta('Avatar HD', '2009'), (title: 'Avatar', year: '2009'));
  });

  test('recent puts the latest saved first', () {
    expect(order(LibrarySort.recent), [1, 4, 3, 5, 2]);
  });

  test('title sorts A to Z ignoring case and accents', () {
    expect(order(LibrarySort.title), [5, 4, 2, 1, 3]);
  });

  test('year ascending is oldest first, ties by title, no year last', () {
    expect(order(LibrarySort.yearAsc), [3, 2, 5, 1, 4]);
  });

  test('year descending is newest first, ties by title, no year last', () {
    expect(order(LibrarySort.yearDesc), [5, 1, 2, 3, 4]);
  });

  test('items without catalog metadata go last', () {
    final withMissing = [item(9, 999), ...items];
    expect(order(LibrarySort.yearAsc, withMissing).last, 9);
    expect(order(LibrarySort.title, withMissing).last, 9);
  });

  test('does not modify the input list', () {
    final copy = [...items];
    order(LibrarySort.yearAsc);
    expect(items, copy);
  });

  test('releaseYear reads ranges and text', () {
    expect(releaseYear('2023-2024'), 2023);
    expect(releaseYear('Desde 2022'), 2022);
    expect(releaseYear('n/a'), isNull);
    expect(releaseYear(null), isNull);
  });
  group('year taken from the title', () {
    test('reads a trailing year in parentheses', () {
      expect(yearFromTitle('Shark Warning (2024)'), 2024);
      expect(yearFromTitle('Vitória (2025)  '), 2025);
    });

    test('ignores years that are part of the name', () {
      expect(yearFromTitle('Blade Runner 2049'), isNull);
      expect(yearFromTitle('2001: Odisea'), isNull);
      expect(yearFromTitle('Sin año'), isNull);
    });

    test('libraryYear prefers the year field', () {
      expect(libraryYear((title: 'Saga (1999)', year: '2004')), 2004);
      expect(libraryYear((title: 'Saga (1999)', year: null)), 1999);
      expect(libraryYear((title: 'Saga', year: '')), isNull);
    });

    test('titles without a year field are ordered by the year in the name', () {
      const named = <int, LibraryMeta>{
        1: (title: 'Parte dos (2004)', year: null),
        2: (title: 'Parte uno (2001)', year: null),
        3: (title: 'Sin año', year: null),
      };
      final ids = [
        for (final i in sortLibraryItems(
          [item(1, 1), item(2, 2), item(3, 3)],
          LibrarySort.yearAsc,
          (i) => named[i.id],
        ))
          i.id,
      ];
      expect(ids, [2, 1, 3]);
    });
  });
}
