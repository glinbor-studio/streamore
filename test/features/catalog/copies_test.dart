import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/media.dart';

List<int> _ids(CopyGroup<Movie> g) => [for (final m in g.copies) m.id];

List<CopyGroup<Movie>> _group(List<Movie> movies) =>
    groupCopies(movies, titleOf: (m) => m.title, yearOf: (m) => m.year);

void main() {
  group('qualityOfTitle', () {
    test('reads the quality tag providers put in titles', () {
      expect(qualityOfTitle('[4K] Tiempo de victoria'), VideoQuality.uhd);
      expect(qualityOfTitle('Dune 2160p'), VideoQuality.uhd);
      expect(qualityOfTitle('La 1 HD 1080'), VideoQuality.fhd);
      expect(qualityOfTitle('Dune (FHD)'), VideoQuality.fhd);
      expect(qualityOfTitle('Antena 3 HD'), VideoQuality.hd);
      expect(qualityOfTitle('Dune 720p'), VideoQuality.hd);
      expect(qualityOfTitle('Dune SD'), VideoQuality.sd);
      expect(qualityOfTitle('Tiempo de victoria (2025)'), isNull);
    });

    test('does not mistake words for quality tags', () {
      expect(qualityOfTitle('Hdtv Stories'), isNull);
      expect(qualityOfTitle('Sdmaria'), isNull);
    });
  });

  group('cleanTitle', () {
    test('drops quality tags and the trailing year', () {
      expect(cleanTitle('[4K] Tiempo de victoria'), 'Tiempo de victoria');
      expect(cleanTitle('Tiempo de victoria (2025)'), 'Tiempo de victoria');
      expect(
        cleanTitle('[4K] Spider-Man - Brand New Day (2026)'),
        'Spider-Man - Brand New Day',
      );
      expect(cleanTitle('Dune 2160p'), 'Dune');
      expect(cleanTitle('La 1 HD 1080'), 'La 1');
    });

    test('keeps titles that only look like they have a year', () {
      expect(cleanTitle('1917'), '1917');
      expect(cleanTitle('Blade Runner 2049'), 'Blade Runner 2049');
      expect(cleanTitle('Spider-Man'), 'Spider-Man');
    });
  });

  test('yearInTitle reads a year in brackets', () {
    expect(yearInTitle('Tiempo de victoria (2025)'), '2025');
    expect(yearInTitle('Blade Runner 2049'), isNull);
    expect(yearInTitle('[4K] Tiempo de victoria'), isNull);
  });

  group('groupCopies', () {
    test('joins the copies of one film, best quality first', () {
      final groups = _group([
        Movie(id: 1, title: 'Tiempo de victoria (2025)', year: '2025'),
        Movie(id: 2, title: '[4K] Tiempo de victoria'),
        Movie(id: 3, title: 'Mother’s Baby'),
      ]);
      expect(groups.map(_ids), [
        [2, 1],
        [3],
      ]);
    });

    test('keeps remakes with different years apart', () {
      final groups = _group([
        Movie(id: 1, title: 'Dune (1984)'),
        Movie(id: 2, title: 'Dune (2021)'),
        Movie(id: 3, title: '[4K] Dune', year: '2021'),
      ]);
      expect(groups.map(_ids), [
        [1],
        [3, 2],
      ]);
    });

    test('reads each title a fixed number of times when sorting', () {
      var reads = 0;
      final movies = [
        for (var i = 0; i < 64; i++)
          Movie(id: i, title: i.isEven ? 'Dune HD' : 'Dune 4K'),
      ];
      groupCopies(
        movies,
        titleOf: (m) {
          reads++;
          return m.title;
        },
        yearOf: (m) => m.year,
      );
      expect(reads, 2 * movies.length);
    });

    test('orders copies by quality, unknown last', () {
      final groups = _group([
        Movie(id: 1, title: 'Dune'),
        Movie(id: 2, title: 'Dune HD'),
        Movie(id: 3, title: 'Dune 1080p'),
        Movie(id: 4, title: 'Dune 4K'),
      ]);
      expect(groups.single.copies.map((m) => m.id), [4, 3, 2, 1]);
    });

    test('a group keeps the place of its first copy', () {
      final groups = _group([
        Movie(id: 1, title: 'B'),
        Movie(id: 2, title: 'A HD'),
        Movie(id: 3, title: '[4K] B'),
      ]);
      expect(groups.map((g) => g.copies.last.id), [1, 2]);
    });
  });

  test('channel copies group by clean name, best quality first', () {
    final groups = groupChannelCopies([
      'La 1 HD',
      'La 1 HD 1080',
      'La 2 HD 1080',
      'M+ LaLiga 1',
      'M+ LaLiga 2',
    ], titleOf: (t) => t);
    expect(
      [for (final g in groups) g.copies],
      [
        ['La 1 HD 1080', 'La 1 HD'],
        ['La 2 HD 1080'],
        ['M+ LaLiga 1'],
        ['M+ LaLiga 2'],
      ],
    );
  });
}
