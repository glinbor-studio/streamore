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
  });
}
