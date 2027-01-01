import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';

void main() {
  test('a rating reads as a mark out of ten', () {
    expect(ratingLabel(7.64), '7.6/10');
    expect(posterSubtitle(year: '2010', rating: 7.6), '2010  ·  7.6/10');
  });

  test('no votes shows no mark, not 0.0/10', () {
    // Providers send 0 for titles nobody has rated.
    expect(ratingLabel(0), isNull);
    expect(ratingLabel(null), isNull);
    expect(posterSubtitle(year: '2010', rating: 0), '2010');
  });
}
