import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/domain/epg.dart';

void main() {
  final now = DateTime.utc(2026, 12, 22, 20, 30);
  EpgProgramme programme(
    String channelId,
    String title,
    int startHour,
    int endHour,
  ) => EpgProgramme(
    channelId: channelId,
    title: title,
    start: DateTime.utc(2026, 12, 22, startHour),
    end: DateTime.utc(2026, 12, 22, endHour),
  );

  test('current programme is found by epg channel id, case-insensitively', () {
    final guide = EpgGuide({
      'La1.es': [
        programme('La1.es', 'Antes', 18, 20),
        programme('La1.es', 'Ahora', 20, 21),
        programme('La1.es', 'Después', 21, 22),
      ],
    });

    expect(guide.currentFor([' la1.ES '], now)?.title, 'Ahora');
    expect(guide.currentFor(['otra'], now), isNull);
    expect(guide.currentFor([null, ''], now), isNull);
  });

  test('a copy group tries every copy id in order', () {
    final guide = EpgGuide({
      'gol.es': [programme('gol.es', 'Partido', 20, 22)],
    });

    expect(guide.currentFor([null, 'gol.es'], now)?.title, 'Partido');
  });

  test('progress is the elapsed fraction, clamped', () {
    final current = programme('a', 'Ahora', 20, 21);

    expect(current.progressAt(now), 0.5);
    expect(current.progressAt(DateTime.utc(2026, 12, 22, 19)), 0);
    expect(current.progressAt(DateTime.utc(2026, 12, 22, 22)), 1);
  });

  test('the card line shows local times and the title', () {
    final current = EpgProgramme(
      channelId: 'a',
      title: 'Telediario',
      start: DateTime(2026, 12, 22, 20),
      end: DateTime(2026, 12, 22, 21, 5),
    );

    expect(current.cardLine, '20:00–21:05 · Telediario');
    expect(current.rangeLine, '20:00–21:05');
  });

  test('the player line says Ahora and the local end time', () {
    final current = EpgProgramme(
      channelId: 'a',
      title: 'Telediario',
      start: DateTime(2026, 12, 22, 20),
      end: DateTime(2026, 12, 22, 21, 5),
    );

    expect(current.nowLine, 'Ahora: Telediario · hasta 21:05');
  });

  test('the schedule tries every copy and starts at the current one', () {
    final guide = EpgGuide({
      // The best copy only has a programme that already ended; the
      // next copy has the running one, so its schedule wins.
      'la1-4k.es': [programme('la1-4k.es', 'Viejo', 18, 20)],
      'la1.es': [
        programme('la1.es', 'Antes', 19, 20),
        programme('la1.es', 'Ahora', 20, 21),
        programme('la1.es', 'Después', 21, 22),
      ],
    });

    final schedule = guide.scheduleFor(['la1-4k.es', 'la1.es'], now);

    expect(schedule.map((p) => p.title), ['Ahora', 'Después']);
  });

  test('the schedule falls back to upcoming when nothing is on', () {
    final guide = EpgGuide({
      'la1.es': [
        programme('la1.es', 'Antes', 18, 20),
        programme('la1.es', 'Luego', 21, 22),
      ],
    });

    expect(guide.scheduleFor(['la1.es'], now).map((p) => p.title), ['Luego']);
    expect(guide.scheduleFor(['otra'], now), isEmpty);
  });

  group('resolveEpgSchedule', () {
    final guide = EpgGuide({
      'la1.es': [
        programme('la1.es', 'XMLTV ahora', 20, 21),
        programme('la1.es', 'XMLTV después', 21, 22),
      ],
    });
    final short = [
      programme('short', 'Short ahora', 20, 21),
      programme('short', 'Short después', 21, 22),
    ];

    test('XMLTV wins when it has a programme running', () {
      final schedule = resolveEpgSchedule(
        guide: guide,
        epgChannelIds: ['la1.es'],
        shortEpg: short,
        now: now,
      );

      expect(schedule.first.title, 'XMLTV ahora');
    });

    test('the short EPG fills in when XMLTV does not match', () {
      final schedule = resolveEpgSchedule(
        guide: guide,
        epgChannelIds: ['sin-guia.es'],
        shortEpg: short,
        now: now,
      );

      expect(schedule.map((p) => p.title), ['Short ahora', 'Short después']);
    });

    test('the short EPG wins over an XMLTV gap with only upcoming', () {
      final gappy = EpgGuide({
        'la1.es': [programme('la1.es', 'XMLTV luego', 21, 22)],
      });

      final schedule = resolveEpgSchedule(
        guide: gappy,
        epgChannelIds: ['la1.es'],
        shortEpg: short,
        now: now,
      );

      expect(schedule.first.title, 'Short ahora');
    });

    test('without a running programme anywhere, upcoming still shows', () {
      final schedule = resolveEpgSchedule(
        guide: guide,
        epgChannelIds: ['sin-guia.es'],
        shortEpg: [programme('short', 'Short luego', 21, 22)],
        now: now,
      );

      expect(schedule.map((p) => p.title), ['Short luego']);
      expect(
        resolveEpgSchedule(
          guide: EpgGuide.empty,
          epgChannelIds: const [],
          shortEpg: const [],
          now: now,
        ),
        isEmpty,
      );
    });
  });
}
