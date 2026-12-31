// Renders the guide of the player with one reminder set. Separate file
// because the base code may not have it.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/programme_reminder.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/epg_guide_panel.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';

import 'screenshot_harness.dart';

final _now = DateTime(2026, 1, 14, 20, 10);

EpgProgramme _programme(String title, int start, {String? desc}) =>
    EpgProgramme(
      channelId: 'nova.es',
      title: title,
      start: DateTime(2026, 1, 14, start),
      end: DateTime(2026, 1, 14, start + 1),
      description: desc,
    );

final List<EpgProgramme> _schedule = [
  _programme('Partido en directo', 20, desc: 'La previa y el partido.'),
  _programme('Resumen del partido', 21, desc: 'Los goles de la jornada.'),
  _programme('Rueda de prensa', 22),
  _programme('La tertulia deportiva', 23),
];

void _suite(String platform, Size size, double dpr) {
  testScreenshots('$platform player guide reminder', (tester) async {
    tester.view
      ..physicalSize = size * dpr
      ..devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
    if (platform == 'windows') {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    }
    try {
      await loadScreenshotFonts(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            playerRemindersProvider.overrideWithValue([
              ProgrammeReminder.forProgramme(
                accountKey: 'a',
                channelId: 1,
                channelTitle: 'Nova Deportes 1',
                epgChannelId: 'nova.es',
                programme: _schedule[2],
                now: _now,
              ),
            ]),
            reminderToggleProvider.overrideWithValue(
              (_, _, _, _) async => null,
            ),
          ],
          child: fakeVideo(
            Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => showEpgGuide(
                    context,
                    channelTitle: 'Nova Deportes 1',
                    schedule: _schedule,
                    now: _now,
                    channel: const PlaybackTarget(
                      kind: PlaybackKind.live,
                      id: 1,
                      title: 'Nova Deportes 1',
                      url: 'demo',
                    ),
                  ),
                  child: const Text('Guía'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Guía'));
      await tester.pumpAndSettle();
      if (platform == 'tv') {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      }
      await shotScreenshot(tester, '$platform-50-player-guide-reminder', dpr);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  _suite('android', const Size(892, 412), 2.625);
  _suite('tv', const Size(960, 540), 2);
  _suite('windows', const Size(1280, 800), 1);
}
