import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/epg_grid.dart';

void main() {
  EpgProgramme programme(
    String title,
    DateTime start,
    DateTime end, {
    String channelId = 'la1.es',
    String? description,
  }) => EpgProgramme(
    channelId: channelId,
    title: title,
    start: start,
    end: end,
    description: description,
  );

  // Local time on Friday 25 December 2026 unless a day is given.
  DateTime at(int hour, [int minute = 0, int day = 25]) =>
      DateTime(2026, 12, day, hour, minute);

  group('epgGridFloor', () {
    test('floors to the previous half hour', () {
      expect(epgGridFloor(at(20, 14)), at(20));
      expect(epgGridFloor(at(20, 30)), at(20, 30));
      expect(epgGridFloor(at(20, 59)), at(20, 30));
      expect(epgGridFloor(at(20)), at(20));
    });

    test('just after midnight floors within the new day', () {
      expect(epgGridFloor(at(0, 10, 26)), at(0, 0, 26));
      expect(epgGridFloor(at(0, 45, 26)), at(0, 30, 26));
    });

    test('a UTC instant is floored by its local wall clock', () {
      final floored = epgGridFloor(at(20, 45).toUtc());

      expect(floored, at(20, 30));
      expect(floored.isUtc, isFalse);
    });
  });

  group('grid origin and initial window', () {
    test('origin is two hours before the floored now', () {
      expect(epgGridOrigin(at(20, 45)), at(18, 30));
      expect(epgGridOrigin(at(20, 5)), at(18));
    });

    test('initial start keeps the now line with some past visible', () {
      expect(epgGridInitialStart(at(20, 45)), at(20));
      expect(epgGridInitialStart(at(20, 5)), at(19, 30));
    });

    test('both cross midnight into the previous day', () {
      final now = at(0, 15, 26);

      expect(epgGridOrigin(now), at(22));
      expect(epgGridInitialStart(now), at(23, 30));
    });
  });

  group('tonight and tomorrow jumps', () {
    test('tonight is today at 21:00', () {
      expect(epgTonightStart(at(18)), at(21));
      expect(epgTonightStart(at(9, 30)), at(21));
    });

    test('tonight stays today once 21:00 has passed', () {
      expect(epgTonightStart(at(21)), at(21));
      expect(epgTonightStart(at(22, 30)), at(21));
      expect(epgTonightStart(at(23, 59)), at(21));
    });

    test('after midnight tonight is the new day at 21:00', () {
      expect(epgTonightStart(at(0, 30, 26)), at(21, 0, 26));
    });

    test('tomorrow is the next day at 08:00', () {
      expect(epgTomorrowStart(at(18)), at(8, 0, 26));
      expect(epgTomorrowStart(at(23, 59)), at(8, 0, 26));
      expect(epgTomorrowStart(at(0, 30, 26)), at(8, 0, 27));
    });

    test('tomorrow crosses month and year ends', () {
      expect(
        epgTomorrowStart(DateTime(2026, 12, 31, 23)),
        DateTime(2027, 1, 1, 8),
      );
      expect(
        epgTomorrowStart(DateTime(2027, 1, 31, 12)),
        DateTime(2027, 2, 1, 8),
      );
    });
  });

  group('epgProgrammePhase', () {
    final show = programme('Telediario', at(20), at(21));

    test('past, current and future around the programme', () {
      expect(epgProgrammePhase(show, at(19, 59)), EpgProgrammePhase.future);
      expect(epgProgrammePhase(show, at(20, 30)), EpgProgrammePhase.current);
      expect(epgProgrammePhase(show, at(21, 1)), EpgProgrammePhase.past);
    });

    test('the start instant is current and the end instant is past', () {
      expect(epgProgrammePhase(show, at(20)), EpgProgrammePhase.current);
      expect(epgProgrammePhase(show, at(21)), EpgProgrammePhase.past);
    });
  });

  group('epgGridBlocks', () {
    final windowStart = at(20);
    final windowEnd = at(22);

    List<EpgGridBlock> blocks(List<EpgProgramme> programmes) => epgGridBlocks(
      programmes,
      windowStart: windowStart,
      windowEnd: windowEnd,
    );

    test('blocks are ordered by start with their offsets', () {
      final result = blocks([
        programme('Después', at(21), at(22)),
        programme('Ahora', at(20), at(21)),
      ]);

      expect(result.map((b) => b.programme.title), ['Ahora', 'Después']);
      expect(result.first.startOffset, Duration.zero);
      expect(result.first.duration, const Duration(hours: 1));
      expect(result.first.clippedStart, isFalse);
      expect(result.last.startOffset, const Duration(hours: 1));
      expect(result.last.duration, const Duration(hours: 1));
    });

    test('a gap before a programme is kept in its offset', () {
      final result = blocks([programme('Tarde', at(21, 15), at(22))]);

      expect(result.single.startOffset, const Duration(hours: 1, minutes: 15));
      expect(result.single.duration, const Duration(minutes: 45));
    });

    test('a programme running into the window is clipped at the left', () {
      final result = blocks([programme('Empezó antes', at(19), at(21))]);

      expect(result.single.startOffset, Duration.zero);
      expect(result.single.duration, const Duration(hours: 1));
      expect(result.single.clippedStart, isTrue);
    });

    test('a programme running past the window is clipped at the right', () {
      final result = blocks([programme('Sigue después', at(21), at(23))]);

      expect(result.single.startOffset, const Duration(hours: 1));
      expect(result.single.duration, const Duration(hours: 1));
      expect(result.single.clippedStart, isFalse);
    });

    test('a programme covering the whole window fills it', () {
      final result = blocks([programme('Película', at(19), at(23))]);

      expect(result.single.startOffset, Duration.zero);
      expect(result.single.duration, const Duration(hours: 2));
      expect(result.single.clippedStart, isTrue);
    });

    test('programmes outside the window are dropped', () {
      final result = blocks([
        programme('Antes', at(18), at(19)),
        programme('Acaba al abrir', at(19), at(20)),
        programme('Empieza al cerrar', at(22), at(23)),
        programme('Después', at(23), at(23, 30)),
      ]);

      expect(result, isEmpty);
    });

    test('programmes with an invalid duration are dropped', () {
      final result = blocks([
        programme('Sin duración', at(20, 30), at(20, 30)),
        programme('Al revés', at(21), at(20, 30)),
        programme('Válido', at(20), at(21)),
      ]);

      expect(result.map((b) => b.programme.title), ['Válido']);
    });

    test('an overlapping programme is clipped to the previous end', () {
      final result = blocks([
        programme('Primero', at(20), at(21)),
        programme('Solapado', at(20, 30), at(21, 30)),
      ]);

      expect(result, hasLength(2));
      expect(result.last.programme.title, 'Solapado');
      expect(result.last.startOffset, const Duration(hours: 1));
      expect(result.last.duration, const Duration(minutes: 30));
      expect(result.last.clippedStart, isTrue);
    });

    test('a programme fully under the previous one is dropped', () {
      final result = blocks([
        programme('Primero', at(20), at(22)),
        programme('Dentro', at(20, 30), at(21)),
      ]);

      expect(result.map((b) => b.programme.title), ['Primero']);
    });

    test('exact duplicates appear once', () {
      final show = programme('Telediario', at(20), at(21), description: 'x');
      final result = blocks([
        show,
        programme('Telediario', at(20), at(21), description: 'x'),
      ]);

      expect(result, hasLength(1));
    });

    test('of two programmes starting together the first one wins', () {
      final result = blocks([
        programme('Primero', at(20), at(21)),
        programme('Segundo', at(20), at(21, 30)),
      ]);

      expect(result.first.programme.title, 'Primero');
      expect(result.last.programme.title, 'Segundo');
      expect(result.last.startOffset, const Duration(hours: 1));
      expect(result.last.duration, const Duration(minutes: 30));
    });

    test('an empty or inverted window yields no blocks', () {
      final show = programme('Telediario', at(20), at(21));

      expect(
        epgGridBlocks([show], windowStart: at(20), windowEnd: at(20)),
        isEmpty,
      );
      expect(
        epgGridBlocks([show], windowStart: at(22), windowEnd: at(20)),
        isEmpty,
      );
      expect(blocks(const []), isEmpty);
    });

    test('the input list is not modified', () {
      final input = [
        programme('Después', at(21), at(22)),
        programme('Ahora', at(20), at(21)),
      ];

      blocks(input);

      expect(input.map((p) => p.title), ['Después', 'Ahora']);
    });
  });

  group('epgGridDayLabel', () {
    test('today and tomorrow carry their prefix', () {
      final now = at(18);

      expect(epgGridDayLabel(at(21), now), 'Hoy · viernes 25 dic');
      expect(epgGridDayLabel(at(8, 0, 26), now), 'Mañana · sábado 26 dic');
    });

    test('other days have no prefix', () {
      final now = at(18);

      expect(epgGridDayLabel(at(8, 0, 27), now), 'domingo 27 dic');
      expect(epgGridDayLabel(at(8, 0, 24), now), 'jueves 24 dic');
    });

    test('tomorrow crosses the year end', () {
      expect(
        epgGridDayLabel(DateTime(2027, 1, 1, 8), DateTime(2026, 12, 31, 23)),
        'Mañana · viernes 1 ene',
      );
    });

    test('a UTC instant is labelled by its local day', () {
      expect(
        epgGridDayLabel(at(0, 30, 26).toUtc(), at(18)),
        'Mañana · sábado 26 dic',
      );
    });
  });

  group('epgDurationLabel', () {
    test('minutes, whole hours and mixed durations', () {
      expect(epgDurationLabel(Duration.zero), '0 min');
      expect(epgDurationLabel(const Duration(minutes: 45)), '45 min');
      expect(epgDurationLabel(const Duration(hours: 1)), '1 h');
      expect(epgDurationLabel(const Duration(minutes: 90)), '1 h 30 min');
      expect(epgDurationLabel(const Duration(hours: 2)), '2 h');
      expect(epgDurationLabel(const Duration(minutes: 125)), '2 h 5 min');
    });

    test('sub-minute remainders truncate and negatives read as zero', () {
      expect(
        epgDurationLabel(const Duration(minutes: 45, seconds: 50)),
        '45 min',
      );
      expect(epgDurationLabel(const Duration(minutes: -10)), '0 min');
    });
  });
}
