import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/domain/channel_prefs.dart';

void main() {
  group('remembered channel copies', () {
    final now = DateTime(2026, 12, 23, 12);

    test('remembers one copy per group and replaces it', () {
      var prefs = const ChannelPrefs()
          .withRememberedCopy(10, 11, now: now)
          .withRememberedCopy(20, 21, now: now)
          .withRememberedCopy(10, 12, now: now);

      expect(prefs.rememberedCopyId(10, now: now), 12);
      expect(prefs.rememberedCopyIds(now: now), {10: 12, 20: 21});
      expect(prefs.rememberedCopies, hasLength(2));

      prefs = prefs.withoutRememberedCopy(10, copyId: 11, now: now);
      expect(prefs.rememberedCopyId(10, now: now), 12);
      prefs = prefs.withoutRememberedCopy(10, copyId: 12, now: now);
      expect(prefs.rememberedCopyId(10, now: now), isNull);
      expect(prefs.rememberedCopyId(20, now: now), 21);
    });

    test('expires after thirty days', () {
      final prefs = const ChannelPrefs().withRememberedCopy(10, 11, now: now);

      expect(
        prefs.rememberedCopyId(10, now: now.add(const Duration(days: 30))),
        11,
      );
      expect(
        prefs.rememberedCopyId(
          10,
          now: now.add(const Duration(days: 30, seconds: 1)),
        ),
        isNull,
      );
    });

    test('keeps at most one hundred groups, newest first', () {
      var prefs = const ChannelPrefs();
      for (var group = 0; group < 105; group++) {
        prefs = prefs.withRememberedCopy(
          group,
          group + 1000,
          now: now.add(Duration(seconds: group)),
        );
      }

      expect(prefs.rememberedCopies, hasLength(ChannelPrefs.maxRemembered));
      expect(prefs.rememberedCopyId(104, now: now), 1104);
      expect(prefs.rememberedCopyId(0, now: now), isNull);
      expect(prefs.rememberedCopies.first.groupId, 104);
    });

    test('round trips through JSON without any URL', () {
      final prefs = const ChannelPrefs(
        favorites: [1],
        recent: [2],
      ).withRememberedCopy(10, 11, now: now);
      final encoded = jsonEncode(prefs.toJson());
      final restored = ChannelPrefs.fromJson(jsonDecode(encoded));

      expect(restored.favorites, [1]);
      expect(restored.recent, [2]);
      expect(restored.rememberedCopyId(10, now: now), 11);
      expect(encoded, isNot(contains('http')));
      expect(encoded, isNot(contains('url')));
    });

    test('old and malformed JSON still loads', () {
      expect(
        ChannelPrefs.fromJson(const {
          'favorites': [1],
          'recent': [2],
        }).favorites,
        [1],
      );
      final prefs = ChannelPrefs.fromJson({
        'favorites': const [1],
        'recent': const [2],
        'rememberedCopies': [
          const {'groupId': 10, 'copyId': 11, 'confirmedAtMs': 'soon'},
          const {'groupId': '10', 'copyId': 11, 'confirmedAtMs': 1},
          'junk',
          {
            'groupId': 10,
            'copyId': 11,
            'confirmedAtMs': now.millisecondsSinceEpoch,
          },
        ],
      });

      expect(prefs.rememberedCopyId(10, now: now), 11);
    });

    test('favourite and recent changes keep remembered copies', () {
      final prefs = const ChannelPrefs()
          .withRememberedCopy(10, 11, now: now)
          .toggleFavoriteGroup([10, 11])
          .withRecentGroup(11, [10, 11]);

      expect(prefs.rememberedCopyId(10, now: now), 11);
      expect(prefs.favorites, [10]);
      expect(prefs.recent, [11]);
    });

    test('empty remembered copies stay out of the stored JSON', () {
      expect(const ChannelPrefs(favorites: [1]).toJson(), {
        'favorites': [1],
        'recent': <int>[],
      });
    });
  });
}
