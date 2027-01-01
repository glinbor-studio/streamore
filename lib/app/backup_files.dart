import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:streamora/app/backup.dart';

/// Thrown when the device has no app to choose a file with, as on some TVs.
class NoFilePickerException implements Exception {
  /// Creates the exception.
  const new();
}

/// Saves and opens the file of a copy where the user chooses.
abstract interface class BackupFiles {
  /// Asks where to save [bytes]. False when the user cancels.
  Future<bool> save(String name, Uint8List bytes);

  /// Asks for a file and reads it. Null when the user cancels.
  Future<Uint8List?> open();
}

/// Opens the system dialog to save a copy.
typedef BackupSaver = Future<Uri?> Function({
  required String fileName,
  required Uint8List bytes,
  String? dialogTitle,
  String? initialDirectory,
  List<String>? saveExtensions,
});

/// Opens the system dialog to choose a copy.
typedef BackupPicker = Future<PlatformFile?> Function({
  String? dialogTitle,
  String? initialDirectory,
  FileType? type,
  List<String>? allowedExtensions,
});

Future<Uri?> _saveFile({
  required String fileName,
  required Uint8List bytes,
  String? dialogTitle,
  String? initialDirectory,
  List<String>? saveExtensions,
}) => FilePicker.saveFile(
  fileName: fileName,
  bytes: bytes,
  mimeType: 'application/json',
  dialogTitle: dialogTitle,
  initialDirectory: initialDirectory,
  windowsOptions: WindowsOptions(saveExtensions: saveExtensions),
);

Future<PlatformFile?> _pickFile({
  String? dialogTitle,
  String? initialDirectory,
  FileType? type,
  List<String>? allowedExtensions,
}) => FilePicker.pickFile(
  dialogTitle: dialogTitle,
  initialDirectory: initialDirectory,
  type: type ?? FileType.any,
  allowedExtensions: allowedExtensions,
);

Future<String?> _documents() async {
  try {
    return (await getApplicationDocumentsDirectory()).path;
  } on Object {
    return null;
  }
}

/// [BackupFiles] over the system file picker.
///
/// On Windows the dialogs open in Documents with a Spanish title and
/// show only copies (`.json`); without that they opened in the app's
/// working folder, `C:\Windows\System32` for an installed app.
class DeviceBackupFiles implements BackupFiles {
  /// Creates the files; the arguments are for tests.
  const new({
    this.saver = _saveFile,
    this.picker = _pickFile,
    this.documents = _documents,
  });

  /// Opens the save dialog.
  final BackupSaver saver;

  /// Opens the open dialog.
  final BackupPicker picker;

  /// Finds the Documents folder, where the Windows dialogs start.
  final Future<String?> Function() documents;

  bool get _windows => defaultTargetPlatform == TargetPlatform.windows;

  @override
  Future<bool> save(String name, Uint8List bytes) => _picking(() async {
    final windows = _windows;
    return await saver(
          fileName: name,
          bytes: bytes,
          dialogTitle: windows ? 'Guardar la copia de Streamore' : null,
          initialDirectory: windows ? await documents() : null,
          saveExtensions: windows ? const ['json'] : null,
        ) !=
        null;
  });

  @override
  Future<Uint8List?> open() => _picking(() async {
    final windows = _windows;
    // Any type on Android: some apps do not label the file as JSON and
    // would show it greyed out.
    final file = await picker(
      dialogTitle: windows ? 'Elegir una copia de Streamore' : null,
      initialDirectory: windows ? await documents() : null,
      type: windows ? FileType.custom : FileType.any,
      allowedExtensions: windows ? const ['json'] : null,
    );
    if (file == null) return null;
    if ((await file.length() ?? 0) > maxBackupBytes) {
      throw const BackupException(BackupProblem.tooLarge);
    }
    return await file.readAsBytes();
  });

  Future<T> _picking<T>(Future<T> Function() pick) async {
    try {
      return await pick();
    } on PlatformException catch (error) {
      if (error.code == 'explorer_not_found') {
        throw const NoFilePickerException();
      }
      rethrow;
    }
  }
}
