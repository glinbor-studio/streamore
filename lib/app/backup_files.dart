import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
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

/// [BackupFiles] over the system file picker.
class DeviceBackupFiles implements BackupFiles {
  /// Creates the files.
  const new();

  @override
  Future<bool> save(String name, Uint8List bytes) => _picking(
    () async =>
        await FilePicker.saveFile(
          fileName: name,
          bytes: bytes,
          mimeType: 'application/json',
        ) !=
        null,
  );

  @override
  Future<Uint8List?> open() => _picking(() async {
    // Any type: some apps do not label the file as JSON and would show it
    // greyed out.
    final file = await FilePicker.pickFile();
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
