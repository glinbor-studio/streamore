import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/updates/domain/app_version.dart';
import 'package:streamora/features/updates/domain/update_release.dart';

void main() {
  group('AppVersion', () {
    test('parses tags and plain versions', () {
      expect(AppVersion.tryParse('v0.11.0')?.toString(), '0.11.0');
      expect(AppVersion.tryParse('0.10.0')?.label, 'v0.10.0');
      expect(AppVersion.tryParse('1.2')?.toString(), '1.2.0');
      expect(AppVersion.tryParse('v1.0.0+3')?.toString(), '1.0.0');
    });

    test('rejects prereleases and junk', () {
      expect(AppVersion.tryParse('v0.12.0-beta.1'), isNull);
      expect(AppVersion.tryParse('pr-180'), isNull);
      expect(AppVersion.tryParse(''), isNull);
      expect(AppVersion.tryParse('vX.Y.Z'), isNull);
    });

    test('compares numerically, not as text', () {
      final older = AppVersion.tryParse('v0.9.0')!;
      final newer = AppVersion.tryParse('v0.11.0')!;
      expect(newer > older, isTrue);
      expect(older < newer, isTrue);
      expect(newer == AppVersion.tryParse('0.11.0'), isTrue);
      expect(AppVersion.tryParse('v1.0.0')! > newer, isTrue);
    });
  });

  group('update notice rules', () {
    final installed = AppVersion.tryParse('v0.10.0')!;
    final latest = UpdateRelease(
      version: AppVersion.tryParse('v0.11.0')!,
      notes: 'Novedades',
      assets: const [],
    );

    test('prompts when a newer release exists on the github channel', () {
      expect(
        shouldShowUpdateNotice(
          channel: UpdateChannel.github,
          installed: installed,
          latest: latest,
          dismissedVersion: null,
        ),
        isTrue,
      );
    });

    test('later keeps prompting on the next opening', () {
      // Later stores nothing: with no dismissed version the next
      // launch prompts again.
      expect(
        shouldShowUpdateNotice(
          channel: UpdateChannel.github,
          installed: installed,
          latest: latest,
          dismissedVersion: null,
        ),
        isTrue,
      );
    });

    test('no silences that version but not a still newer one', () {
      expect(
        shouldShowUpdateNotice(
          channel: UpdateChannel.github,
          installed: installed,
          latest: latest,
          dismissedVersion: latest.version,
        ),
        isFalse,
      );
      final evenNewer = UpdateRelease(
        version: AppVersion.tryParse('v0.12.0')!,
        notes: '',
        assets: const [],
      );
      expect(
        shouldShowUpdateNotice(
          channel: UpdateChannel.github,
          installed: installed,
          latest: evenNewer,
          dismissedVersion: latest.version,
        ),
        isTrue,
      );
    });

    test('store and test channels never prompt', () {
      for (final channel in UpdateChannel.values) {
        if (channel == UpdateChannel.github) continue;
        expect(
          shouldShowUpdateNotice(
            channel: channel,
            installed: installed,
            latest: latest,
            dismissedVersion: null,
          ),
          isFalse,
        );
      }
    });

    test('no prompt when already on the latest or unknown version', () {
      expect(
        shouldShowUpdateNotice(
          channel: UpdateChannel.github,
          installed: latest.version,
          latest: latest,
          dismissedVersion: null,
        ),
        isFalse,
      );
      expect(
        shouldShowUpdateNotice(
          channel: UpdateChannel.github,
          installed: null,
          latest: latest,
          dismissedVersion: null,
        ),
        isFalse,
      );
      expect(
        shouldShowUpdateNotice(
          channel: UpdateChannel.github,
          installed: installed,
          latest: null,
          dismissedVersion: null,
        ),
        isFalse,
      );
    });

    test('pending dot survives saying no', () {
      expect(hasPendingUpdate(installed: installed, latest: latest), isTrue);
      expect(
        hasPendingUpdate(installed: latest.version, latest: latest),
        isFalse,
      );
    });
  });

  group('asset selection', () {
    final release = UpdateRelease(
      version: AppVersion.tryParse('v0.11.0')!,
      notes: '',
      assets: const [
        ReleaseAsset(
          name: 'streamore-android-v0.11.0.apk',
          downloadUrl: 'https://example.invalid/arm64.apk',
        ),
        ReleaseAsset(
          name: 'streamore-android-legacy-v0.11.0.apk',
          downloadUrl: 'https://example.invalid/legacy.apk',
        ),
        ReleaseAsset(
          name: 'streamore-android.apk',
          downloadUrl: 'https://example.invalid/alias.apk',
        ),
        ReleaseAsset(
          name: 'streamore-windows-v0.11.0-setup.exe',
          downloadUrl: 'https://example.invalid/setup.exe',
        ),
        ReleaseAsset(
          name: 'streamore-windows-setup.exe',
          downloadUrl: 'https://example.invalid/alias.exe',
        ),
      ],
    );

    test('picks the file with the fixed name of each system', () {
      expect(
        release.assetFor(UpdateTarget.android)?.name,
        'streamore-android.apk',
      );
      expect(
        release.assetFor(UpdateTarget.windows)?.name,
        'streamore-windows-setup.exe',
      );
    });

    test('television downloads the phone file', () {
      expect(
        release.assetFor(UpdateTarget.television)?.name,
        'streamore-android.apk',
      );
    });

    test('unsupported devices download nothing', () {
      expect(release.assetFor(UpdateTarget.unsupported), isNull);
    });
  });

  group('release notes cleanup', () {
    test('drops the downloads guide and markdown marks', () {
      const body = '''
## Descargas

- **Android**: `streamore-android-v0.11.0.apk`
- **Código Downloader**: `4392890`

## Novedades

- **Guía completa**: la parrilla de [todos los canales](https://example.invalid).
- Arranque más rápido.
''';
      final cleaned = cleanReleaseNotes(body);
      expect(cleaned, contains('Guía completa'));
      expect(cleaned, contains('todos los canales'));
      expect(cleaned, isNot(contains('Descargas')));
      expect(cleaned, isNot(contains('4392890')));
      expect(cleaned, isNot(contains('**')));
      expect(cleaned, isNot(contains('https://')));
    });

    test('keeps plain notes as they are', () {
      expect(cleanReleaseNotes('Arreglos varios.'), 'Arreglos varios.');
      expect(cleanReleaseNotes(''), '');
    });
  });

  group('build info', () {
    test('parses channel names, defaulting to test', () {
      expect(UpdateChannel.parse('github'), UpdateChannel.github);
      expect(UpdateChannel.parse('store'), UpdateChannel.store);
      expect(UpdateChannel.parse('amazon'), UpdateChannel.amazon);
      expect(UpdateChannel.parse('prueba'), UpdateChannel.test);
      expect(UpdateChannel.parse(''), UpdateChannel.test);
      expect(UpdateChannel.parse('whatever'), UpdateChannel.test);
    });
  });
}
