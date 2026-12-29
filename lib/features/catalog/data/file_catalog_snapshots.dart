import 'dart:io';
import 'dart:isolate';

import 'package:path_provider/path_provider.dart';
import 'package:streamora/features/catalog/data/catalog_snapshot_codec.dart';
import 'package:streamora/features/catalog/domain/catalog_snapshot.dart';

/// Catalog lists saved as files in the app's private storage, in one
/// folder per account. Files are read and written off the UI thread.
class FileCatalogSnapshots {
  /// Creates the storage. The folder defaults to the app support directory.
  new({this._folder = getApplicationSupportDirectory});

  final Future<Directory> Function() _folder;

  /// Writes and clears run one at a time, so a write in progress never
  /// leaves files behind after a clear.
  Future<void> _queue = Future<void>.value();

  /// Bumped by [clear]: stores opened before it stop working, so a
  /// download that ends after signing out saves nothing.
  int _generation = 0;

  /// The store of one account. [accountKey] is a folder name and must
  /// not reveal the account.
  CatalogSnapshotStore forAccount(String accountKey) =>
      _AccountSnapshots(this, accountKey, _generation);

  /// Deletes the saved lists of every account.
  Future<void> clear() {
    _generation++;
    return _enqueue(() async {
      final root = Directory(await _root());
      if (root.existsSync()) await root.delete(recursive: true);
    });
  }

  /// Deletes the saved lists of one account.
  Future<void> remove(String accountKey) => _enqueue(() async {
    final folder = Directory(
      '${await _root()}${Platform.pathSeparator}$accountKey',
    );
    if (folder.existsSync()) await folder.delete(recursive: true);
  });

  Future<String> _root() async =>
      '${(await _folder()).path}${Platform.pathSeparator}catalog';

  Future<String> _path(String accountKey, CatalogSection section) async => [
    await _root(),
    accountKey,
    '${section.name}.json',
  ].join(Platform.pathSeparator);

  Future<T> _enqueue<T>(Future<T> Function() operation) {
    final result = _queue.then((_) => operation());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}

class _AccountSnapshots implements CatalogSnapshotStore {
  const new(this._files, this._accountKey, this._generation);

  final FileCatalogSnapshots _files;
  final String _accountKey;
  final int _generation;

  bool get _closed => _generation != _files._generation;

  @override
  Future<List<Object>?> read(CatalogSection section) async {
    if (_closed) return null;
    final path = await _files._path(_accountKey, section);
    return await _readInBackground(path, section);
  }

  @override
  Future<bool> write(CatalogSection section, List<Object> items) =>
      _files._enqueue(() async {
        if (_closed) return false;
        final path = await _files._path(_accountKey, section);
        return await _writeInBackground(path, section, items);
      });
}

// Top-level so the isolate closures capture only their arguments.
Future<List<Object>?> _readInBackground(String path, CatalogSection section) =>
    Isolate.run(() {
      final file = File(path);
      if (!file.existsSync()) return null;
      return decodeSnapshot(section, file.readAsStringSync());
    });

Future<bool> _writeInBackground(
  String path,
  CatalogSection section,
  List<Object> items,
) => Isolate.run(() {
  final text = encodeSnapshot(section, items);
  final file = File(path);
  if (file.existsSync() && file.readAsStringSync() == text) return false;
  file.parent.createSync(recursive: true);
  // Written aside and renamed, so a crash never leaves half a file.
  File('$path.tmp')
    ..writeAsStringSync(text, flush: true)
    ..renameSync(path);
  return true;
});
