import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:streamora/features/library/data/prefs_library_repository.dart';
import 'package:streamora/features/library/data/prefs_library_view_repository.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/library/domain/library_repository.dart';

/// Where the local library is stored. Override in tests.
///
/// Lives in the app layer because the catalog detail screens save items and
/// the library screen displays them.
final libraryRepositoryProvider = Provider<LibraryRepository>(
  (ref) => PrefsLibraryRepository(),
);

/// Where the chosen folder view (grid or list) is stored. Override in tests.
final libraryViewRepositoryProvider = Provider<PrefsLibraryViewRepository>(
  (ref) => PrefsLibraryViewRepository(),
);

/// Saved folder view: true for the grid, false for the list, null when none
/// was chosen.
final libraryGridProvider = FutureProvider<bool?>(
  (ref) => ref.watch(libraryViewRepositoryProvider).grid(),
);

/// Folders and saved items of the current session.
final libraryStateProvider = FutureProvider<LibraryState>((ref) async {
  final repo = ref.watch(libraryRepositoryProvider);
  return LibraryState(
    folders: await repo.folders(),
    items: await repo.all(),
    sorts: await repo.sorts(),
  );
});
