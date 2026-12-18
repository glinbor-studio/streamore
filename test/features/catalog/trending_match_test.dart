import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/trending.dart';

TrendingTitle _trend(int rank, String title, {String? original, int? year}) =>
    TrendingTitle(
      tmdbId: rank,
      rank: rank,
      title: title,
      originalTitle: original,
      year: year,
    );

List<String> _titles(List<Movie> movies) => [for (final m in movies) m.title];

void main() {
  group('trendingMatchKey', () {
    test('drops quality tags, language prefixes and the year', () {
      expect(trendingMatchKey('[4K] Dune: Parte Dos (2024)'), 'dune parte dos');
      expect(
        trendingMatchKey('ES | La Sociedad de la Nieve (2023) [HDR]'),
        'sociedad de la nieve',
      );
      expect(trendingMatchKey('Gladiator II - 4K UHD'), 'gladiator ii');
      expect(trendingMatchKey('Tiempo de victoria'), 'tiempo de victoria');
    });

    test('drops season markers from series names', () {
      expect(trendingMatchKey('The Bear - Temporada 3'), 'bear');
      expect(trendingMatchKey('Sueños de libertad T2'), 'suenos de libertad');
      expect(trendingMatchKey('Andor S02'), 'andor');
    });

    test('ignores accents, case and punctuation', () {
      expect(
        trendingMatchKey('Érase una vez... ¡en Hollywood!'),
        'erase una vez en hollywood',
      );
    });
  });

  group('matchTrending', () {
    final catalog = [
      Movie(id: 1, title: '[4K] Dune: Parte Dos (2024)', year: '2024'),
      Movie(id: 2, title: 'Dune: Parte Dos (2024)', year: '2024'),
      Movie(id: 3, title: 'Gladiator (2000)', year: '2000'),
      Movie(id: 4, title: 'Gladiator II (2024)', year: '2024'),
      Movie(id: 5, title: 'Wicked', year: '2024'),
      Movie(id: 6, title: 'Not trending', year: '2024'),
    ];

    test('returns catalog titles in the trending order', () {
      final result = matchTrending(
        [
          _trend(1, 'Wicked', year: 2024),
          _trend(2, 'Gladiator II', year: 2024),
        ],
        catalog,
        yearOf: (m) => m.year,
      );
      expect(_titles(result), ['Wicked', 'Gladiator II (2024)']);
    });

    test('one entry per trending title, the first copy in the catalog', () {
      final result = matchTrending(
        [_trend(1, 'Dune: Parte dos', year: 2024)],
        catalog,
        yearOf: (m) => m.year,
      );
      expect(_titles(result), ['[4K] Dune: Parte Dos (2024)']);
    });

    test('two trending entries with the same title show it once', () {
      final result = matchTrending(
        [
          _trend(1, 'Dune: Parte dos', year: 2024),
          _trend(2, 'Dune: Parte dos', year: 2024),
        ],
        catalog,
        yearOf: (m) => m.year,
      );
      expect(_titles(result), ['[4K] Dune: Parte Dos (2024)']);
    });

    test('copies with and without a year still show once', () {
      final result = matchTrending(
        [
          _trend(1, 'Tiempo de victoria', year: 2025),
          _trend(2, 'Tiempo de victoria', original: 'Nuremberg', year: 2025),
        ],
        [
          Movie(id: 1, title: '[4K] Tiempo de victoria'),
          Movie(id: 2, title: 'Tiempo de victoria (2025)', year: '2025'),
        ],
        yearOf: (m) => m.year,
      );
      expect(result.map((m) => m.id), [1]);
    });

    test('the year tells remakes and sequels apart', () {
      final result = matchTrending(
        [_trend(1, 'Gladiator', year: 2000)],
        [
          Movie(id: 9, title: 'Gladiator', year: '2024'),
          Movie(id: 3, title: 'Gladiator (2000)', year: '2000'),
        ],
        yearOf: (m) => m.year,
      );
      expect(result.map((m) => m.id), [3]);
    });

    test('a year off by one still matches; a missing year matches too', () {
      final result = matchTrending(
        [_trend(1, 'Wicked', year: 2025), _trend(2, 'Dune: Parte dos')],
        catalog,
        yearOf: (m) => m.year,
      );
      expect(_titles(result), ['Wicked', '[4K] Dune: Parte Dos (2024)']);
    });

    test('the original title matches when the provider uses it', () {
      final result = matchTrending(
        [_trend(1, 'Sigue mi voz', original: 'Wicked', year: 2024)],
        catalog,
        yearOf: (m) => m.year,
      );
      expect(_titles(result), ['Wicked']);
    });

    test('series keep matching when the provider year is a later season', () {
      final result = matchTrending(
        [_trend(1, 'The Bear', year: 2022)],
        [Series(id: 1, title: 'The Bear (2025)', year: '2025')],
        yearOf: (s) => s.year,
        laterYearsMatch: true,
      );
      expect(result.map((s) => s.id), [1]);
    });

    test('stops at the limit', () {
      final many = [for (var i = 0; i < 30; i++) _trend(i, 'Title $i')];
      final shelf = [
        for (var i = 0; i < 30; i++) Movie(id: i, title: 'Title $i'),
      ];
      expect(
        matchTrending(many, shelf, yearOf: (m) => m.year, limit: 5),
        hasLength(5),
      );
    });
  });
}
