import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/library/domain/library_repository.dart';
import 'package:streamora/features/library/domain/library_sort.dart';

/// Reads the stored JSON blob, or null when empty.
typedef LibraryBlobReader = Future<String?> Function();

/// Writes the JSON blob.
typedef LibraryBlobWriter = Future<void> Function(String value);

/// Preferences key of the stored blob.
const libraryPrefsKey = 'local_library_v1';

/// How many saved titles are kept.
const maxLibraryItems = 2000;

/// How many user folders are kept.
const maxLibraryFolders = 100;

Future<String?> _readPrefs() =>
    SharedPreferencesAsync().getString(libraryPrefsKey);

Future<void> _writePrefs(String value) =>
    SharedPreferencesAsync().setString(libraryPrefsKey, value);

/// Decoded contents of the stored blob.
class _LibraryData {
  /// Creates data with optional custom folders and items.
  const new({
    this.folders = const [],
    this.items = const [],
    this.sorts = const {},
  });

  /// User-created folders.
  final List<LibraryFolder> folders;

  /// Saved items.
  final List<LibraryItem> items;

  /// Chosen order per folder id; absent means [LibrarySort.recent].
  final Map<String, LibrarySort> sorts;

  /// Copy with some parts replaced. Sorts of folders that no longer exist
  /// are dropped.
  _LibraryData copyWith({
    List<LibraryFolder>? folders,
    List<LibraryItem>? items,
    Map<String, LibrarySort>? sorts,
  }) {
    final nextFolders = folders ?? this.folders;
    final valid = <String>{
      LibraryFolder.movies,
      LibraryFolder.series,
      for (final folder in nextFolders) folder.id,
    };
    return _LibraryData(
      folders: nextFolders,
      items: items ?? this.items,
      sorts: {
        for (final entry in (sorts ?? this.sorts).entries)
          if (valid.contains(entry.key)) entry.key: entry.value,
      },
    );
  }
}

/// [LibraryRepository] storing one JSON blob in shared preferences.
///
/// Only local identifiers are persisted: no title, URL, credential or other
/// provider metadata. Reader and writer are injectable for tests.
class PrefsLibraryRepository implements LibraryRepository {
  /// Creates the repository.
  new({
    LibraryBlobReader reader = _readPrefs,
    LibraryBlobWriter writer = _writePrefs,
  }) : _read = reader,
       _write = writer;

  final LibraryBlobReader _read;
  final LibraryBlobWriter _write;

  Future<_LibraryData> _load() async {
    final raw = await _read();
    if (raw == null || raw.isEmpty) return const _LibraryData();
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final folders = (decoded['folders'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(LibraryFolder.fromJson)
          .whereType<LibraryFolder>()
          .toList();
      final items = (decoded['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(LibraryItem.fromJson)
          .whereType<LibraryItem>()
          .toList();
      final rawSorts = decoded['sorts'];
      final sorts = <String, LibrarySort>{};
      if (rawSorts is Map<String, dynamic>) {
        for (final entry in rawSorts.entries) {
          final sort = LibrarySort.fromKey(entry.value);
          if (sort != LibrarySort.recent) sorts[entry.key] = sort;
        }
      }
      // copyWith drops sorts that point to folders that no longer exist.
      return _LibraryData(
        folders: folders,
        items: items,
      ).copyWith(sorts: sorts);
    } on Object {
      // Corrupted data must never break the app.
      return const _LibraryData();
    }
  }

  Future<void> _save(_LibraryData data) => _write(
    jsonEncode(<String, Object?>{
      'folders': [
        for (final folder in data.folders.take(maxLibraryFolders))
          folder.toJson(),
      ],
      'items': [
        for (final item in data.items.take(maxLibraryItems)) item.toJson(),
      ],
      if (data.sorts.isNotEmpty)
        'sorts': {
          for (final entry in data.sorts.entries) entry.key: entry.value.key,
        },
    }),
  );

  @override
  Future<List<LibraryItem>> all() async {
    final items = (await _load()).items.toList()
      ..sort((a, b) => b.addedAtMs.compareTo(a.addedAtMs));
    return items;
  }

  @override
  Future<List<LibraryFolder>> folders() async {
    final custom = (await _load()).folders;
    return <LibraryFolder>[
      LibraryFolder.defaultFor(LibraryKind.movie),
      LibraryFolder.defaultFor(LibraryKind.series),
      ...custom,
    ];
  }

  @override
  Future<bool> contains(String key) async =>
      (await _load()).items.any((item) => item.key == key);

  @override
  Future<void> add(LibraryItem item) async {
    final data = await _load();
    final valid = <String>{
      LibraryFolder.movies,
      LibraryFolder.series,
      for (final folder in data.folders) folder.id,
    };
    final stored = LibraryItem(
      key: item.key,
      kind: item.kind,
      id: item.id,
      folderId: valid.contains(item.folderId)
          ? item.folderId
          : LibraryFolder.defaultId(item.kind),
      addedAtMs: item.addedAtMs,
    );
    final items = data.items.where((i) => i.key != stored.key).toList()
      ..insert(0, stored);
    await _save(data.copyWith(items: items));
  }

  @override
  Future<void> remove(String key) async {
    final data = await _load();
    await _save(
      data.copyWith(
        items: data.items.where((item) => item.key != key).toList(),
      ),
    );
  }

  @override
  Future<void> move(String key, String folderId) async {
    final data = await _load();
    final valid = <String>{
      LibraryFolder.movies,
      LibraryFolder.series,
      for (final folder in data.folders) folder.id,
    };
    if (!valid.contains(folderId)) return;
    await _save(
      data.copyWith(
        items: [
          for (final item in data.items)
            if (item.key == key)
              LibraryItem(
                key: item.key,
                kind: item.kind,
                id: item.id,
                folderId: folderId,
                addedAtMs: item.addedAtMs,
              )
            else
              item,
        ],
      ),
    );
  }

  @override
  Future<void> createFolder(LibraryFolder folder) async {
    if (folder.isDefault || folder.id.isEmpty || folder.name.isEmpty) return;
    final data = await _load();
    if (data.folders.any((f) => f.id == folder.id)) return;
    await _save(data.copyWith(folders: [...data.folders, folder]));
  }

  @override
  Future<void> deleteFolder(String folderId) async {
    if (folderId == LibraryFolder.movies || folderId == LibraryFolder.series) {
      return;
    }
    final data = await _load();
    await _save(
      data.copyWith(
        folders: data.folders.where((f) => f.id != folderId).toList(),
        items: [
          for (final item in data.items)
            if (item.folderId == folderId)
              LibraryItem(
                key: item.key,
                kind: item.kind,
                id: item.id,
                folderId: LibraryFolder.defaultId(item.kind),
                addedAtMs: item.addedAtMs,
              )
            else
              item,
        ],
      ),
    );
  }

  @override
  Future<void> renameFolder(String folderId, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final data = await _load();
    if (!data.folders.any((f) => f.id == folderId)) return;
    await _save(
      data.copyWith(
        folders: [
          for (final folder in data.folders)
            if (folder.id == folderId)
              LibraryFolder(id: folder.id, name: trimmed)
            else
              folder,
        ],
      ),
    );
  }

  @override
  Future<void> moveFolder(String folderId, int delta) async {
    final data = await _load();
    final from = data.folders.indexWhere((f) => f.id == folderId);
    final to = from + delta;
    if (from < 0 || to < 0 || to >= data.folders.length) return;
    final folders = data.folders.toList();
    folders.insert(to, folders.removeAt(from));
    await _save(data.copyWith(folders: folders));
  }

  @override
  Future<Map<String, LibrarySort>> sorts() async =>
      Map.unmodifiable((await _load()).sorts);

  @override
  Future<void> setSort(String folderId, LibrarySort sort) async {
    final data = await _load();
    final valid = <String>{
      LibraryFolder.movies,
      LibraryFolder.series,
      for (final folder in data.folders) folder.id,
    };
    if (!valid.contains(folderId)) return;
    final sorts = {...data.sorts};
    if (sort == LibrarySort.recent) {
      sorts.remove(folderId);
    } else {
      sorts[folderId] = sort;
    }
    await _save(data.copyWith(sorts: sorts));
  }

  @override
  Future<void> clear() => _save(const _LibraryData());
}
