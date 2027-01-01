import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/domain/header_image_url.dart';

void main() {
  test('asks TMDB for the full-size image', () {
    // 780 px wide backdrops were stretched across a 4K screen.
    expect(
      headerImageUrl('https://image.tmdb.org/t/p/w780/abc.jpg'),
      'https://image.tmdb.org/t/p/original/abc.jpg',
    );
    expect(
      headerImageUrl('http://image.tmdb.org/t/p/w600_and_h900_bestv2/a.jpg'),
      'http://image.tmdb.org/t/p/original/a.jpg',
    );
  });

  test('leaves other images alone', () {
    expect(
      headerImageUrl('http://provider.test/images/w780/abc.jpg'),
      'http://provider.test/images/w780/abc.jpg',
    );
    expect(
      headerImageUrl('https://image.tmdb.org/t/p/original/abc.jpg'),
      'https://image.tmdb.org/t/p/original/abc.jpg',
    );
    expect(headerImageUrl(null), isNull);
  });
}
