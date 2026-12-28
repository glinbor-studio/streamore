import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:streamora/features/updates/data/github_release_repository.dart';
import 'package:streamora/features/updates/data/prefs_update_store.dart';
import 'package:streamora/features/updates/domain/app_version.dart';
import 'package:streamora/features/updates/domain/update_release.dart';
import 'package:streamora/features/updates/domain/update_store.dart';

void main() {
  group('GitHubReleaseRepository', () {
    test('reads the latest stable release without a token', () async {
      late http.Request seen;
      final repository = GitHubReleaseRepository(
        client: MockClient((request) async {
          seen = request;
          return http.Response(
            jsonEncode({
              'tag_name': 'v0.11.0',
              'body': '## Novedades\n\n- Guía completa.',
              'draft': false,
              'prerelease': false,
              'assets': [
                {
                  'name': 'streamore-android-v0.11.0.apk',
                  'browser_download_url': 'https://example.invalid/a.apk',
                },
              ],
            }),
            200,
          );
        }),
      );

      final release = await repository.fetchLatest();

      expect(
        seen.url.toString(),
        'https://api.github.com/repos/glinbor-studio/streamore'
        '/releases/latest',
      );
      expect(seen.headers.containsKey('authorization'), isFalse);
      expect(release?.version.toString(), '0.11.0');
      expect(release?.notes, contains('Guía completa'));
      expect(release?.assets.single.name, 'streamore-android-v0.11.0.apk');
    });

    test('ignores drafts, prereleases and unparseable tags', () async {
      for (final payload in [
        {'tag_name': 'v0.12.0', 'draft': true, 'prerelease': false},
        {'tag_name': 'v0.12.0', 'draft': false, 'prerelease': true},
        {'tag_name': 'nightly', 'draft': false, 'prerelease': false},
      ]) {
        final repository = GitHubReleaseRepository(
          client: MockClient(
            (_) async => http.Response(jsonEncode(payload), 200),
          ),
        );
        expect(await repository.fetchLatest(), isNull);
      }
    });

    test('throws on a server error so callers stay silent', () async {
      final repository = GitHubReleaseRepository(
        client: MockClient((_) async => http.Response('nope', 503)),
      );
      expect(repository.fetchLatest(), throwsA(isA<Exception>()));
    });
  });

  group('PrefsUpdateStore', () {
    test('round-trips cache, check time and dismissed version', () async {
      var stored = '';
      final store = PrefsUpdateStore(
        reader: () async => stored,
        writer: (value) async => stored = value,
      );
      final state = StoredUpdateState(
        lastCheckAt: DateTime.utc(2026, 12, 28, 9),
        cachedRelease: UpdateRelease(
          version: AppVersion.tryParse('v0.11.0')!,
          notes: 'Novedades',
          assets: const [
            ReleaseAsset(name: 'a.apk', downloadUrl: 'https://x.invalid/a'),
          ],
        ),
        dismissedVersion: AppVersion.tryParse('v0.10.5'),
      );

      await store.save(state);
      final loaded = await store.load();

      expect(loaded.lastCheckAt, state.lastCheckAt);
      expect(loaded.cachedRelease?.version.toString(), '0.11.0');
      expect(loaded.cachedRelease?.assets.single.name, 'a.apk');
      expect(loaded.dismissedVersion?.toString(), '0.10.5');
    });

    test('empty or broken storage loads as empty state', () async {
      for (final raw in ['', 'not json', '[]']) {
        final store = PrefsUpdateStore(
          reader: () async => raw,
          writer: (_) async {},
        );
        final loaded = await store.load();
        expect(loaded.lastCheckAt, isNull);
        expect(loaded.cachedRelease, isNull);
        expect(loaded.dismissedVersion, isNull);
      }
    });

    test('cache is fresh for a day', () {
      final state = StoredUpdateState(
        lastCheckAt: DateTime.utc(2026, 12, 28, 9),
      );
      expect(state.isFreshAt(DateTime.utc(2026, 12, 29, 8)), isTrue);
      expect(state.isFreshAt(DateTime.utc(2026, 12, 29, 10)), isFalse);
      expect(const StoredUpdateState().isFreshAt(DateTime.utc(2026)), isFalse);
    });
  });
}
