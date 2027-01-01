import 'package:shared_preferences/shared_preferences.dart';

/// Reads the stored value, or null when nothing is saved.
typedef LibraryViewReader = Future<String?> Function();

/// Writes the stored value.
typedef LibraryViewWriter = Future<void> Function(String value);

/// Preferences key of the stored view.
const libraryViewPrefsKey = 'library_view_v1';

Future<String?> _readView() =>
    SharedPreferencesAsync().getString(libraryViewPrefsKey);

Future<void> _writeView(String value) =>
    SharedPreferencesAsync().setString(libraryViewPrefsKey, value);

/// Stores whether the library shows its folders as a grid or as a list.
///
/// It is a setting of the device, not of the account, so signing out keeps
/// it.
class PrefsLibraryViewRepository {
  /// Creates the repository with injectable reader and writer for tests.
  new({
    LibraryViewReader reader = _readView,
    LibraryViewWriter writer = _writeView,
  }) : _read = reader,
       _write = writer;

  final LibraryViewReader _read;
  final LibraryViewWriter _write;

  /// Whether the saved view is the grid, or null when there is no usable
  /// choice and the screen should follow the window width.
  Future<bool?> grid() async {
    try {
      return switch (await _read()) {
        'grid' => true,
        'list' => false,
        _ => null,
      };
    } on Object {
      return null;
    }
  }

  /// Saves the view: the grid when [grid] is true, the list otherwise.
  Future<void> save({required bool grid}) => _write(grid ? 'grid' : 'list');
}
