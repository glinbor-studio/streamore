import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/app/backup_files.dart';

void main() {
  late Map<String, Object?> saved;
  late Map<String, Object?> picked;

  DeviceBackupFiles files() => DeviceBackupFiles(
    documents: () async => r'C:\Users\someone\Documents',
    saver:
        ({
          required fileName,
          required bytes,
          dialogTitle,
          initialDirectory,
          saveExtensions,
        }) async {
          saved = {
            'fileName': fileName,
            'dialogTitle': dialogTitle,
            'initialDirectory': initialDirectory,
            'saveExtensions': saveExtensions,
          };
          return Uri.file('x.json');
        },
    picker: ({dialogTitle, initialDirectory, type, allowedExtensions}) async {
      picked = {
        'dialogTitle': dialogTitle,
        'initialDirectory': initialDirectory,
        'type': type,
        'allowedExtensions': allowedExtensions,
      };
      return null;
    },
  );

  setUp(() {
    saved = {};
    picked = {};
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test(
    'on Windows the save dialog is in Spanish, in Documents, for JSON',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;

      expect(await files().save('copia.json', Uint8List(1)), isTrue);

      expect(saved['fileName'], 'copia.json');
      expect(saved['dialogTitle'], 'Guardar la copia de Streamore');
      expect(saved['initialDirectory'], r'C:\Users\someone\Documents');
      expect(saved['saveExtensions'], ['json']);
    },
  );

  test(
    'on Windows the open dialog is in Spanish, in Documents, for JSON',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;

      expect(await files().open(), isNull);

      expect(picked['dialogTitle'], 'Elegir una copia de Streamore');
      expect(picked['initialDirectory'], r'C:\Users\someone\Documents');
      expect(picked['type'], FileType.custom);
      expect(picked['allowedExtensions'], ['json']);
    },
  );

  test('on Android the open dialog accepts any file', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    await files().open();

    // Some apps do not label the file as JSON and would grey it out.
    expect(picked['type'], FileType.any);
    expect(picked['allowedExtensions'], isNull);
    expect(picked['initialDirectory'], isNull);
  });
}
