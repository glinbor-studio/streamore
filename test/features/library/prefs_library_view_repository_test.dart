import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/library/data/prefs_library_view_repository.dart';

void main() {
  late String? blob;
  late PrefsLibraryViewRepository repo;

  setUp(() {
    blob = null;
    repo = PrefsLibraryViewRepository(
      reader: () async => blob,
      writer: (value) async => blob = value,
    );
  });

  test('returns null when no view has been chosen', () async {
    expect(await repo.grid(), isNull);
  });

  test('saves and restores the chosen view', () async {
    await repo.save(grid: true);
    expect(blob, 'grid');
    expect(await repo.grid(), isTrue);

    await repo.save(grid: false);
    expect(blob, 'list');
    expect(await repo.grid(), isFalse);
  });

  test('unknown values count as no choice', () async {
    blob = 'mosaic';
    expect(await repo.grid(), isNull);
  });

  test('a failed read counts as no choice', () async {
    repo = PrefsLibraryViewRepository(
      reader: () async => throw StateError('unreadable'),
      writer: (value) async {},
    );
    expect(await repo.grid(), isNull);
  });
}
