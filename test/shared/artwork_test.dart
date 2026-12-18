import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/user_agent_client.dart';
import 'package:streamora/shared/widgets/artwork.dart';
import 'package:streamora/shared/widgets/artwork_cache.dart';

Widget _artworkAt(double width, double height) => MediaQuery(
  data: const MediaQueryData(devicePixelRatio: 2),
  child: MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: width,
        height: height,
        child: const Artwork(
          title: 'Póster',
          imageUrl: 'https://example.test/a.jpg',
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('the placeholder clears quickly once the image arrives', (
    tester,
  ) async {
    await tester.pumpWidget(_artworkAt(140, 210));

    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );

    // The package default keeps the placeholder title visible for a second
    // over the poster, and every fading poster costs extra paint while
    // scrolling.
    expect(image.fadeOutDuration, lessThanOrEqualTo(Durations.short3));
    expect(image.fadeInDuration, lessThanOrEqualTo(Durations.short4));
  });

  testWidgets('a file: address shows the saved image without the network', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 100,
            height: 150,
            child: Artwork(
              title: 'Póster',
              imageUrl: Uri.file('/dl/movie_1.cover').toString(),
            ),
          ),
        ),
      ),
    );

    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('bounds decode size without resizing the downloaded file', (
    tester,
  ) async {
    await tester.pumpWidget(_artworkAt(140, 210));

    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );

    expect(image.memCacheWidth, 280);
    expect(image.memCacheHeight, 420);
    expect(image.maxWidthDiskCache, isNull);
    expect(image.maxHeightDiskCache, isNull);
    expect(image.cacheManager, same(artworkCacheManager));
    expect(image.httpHeaders, {'User-Agent': xtreamUserAgent});
  });

  testWidgets('keeps unbounded artwork behavior', (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(devicePixelRatio: 2),
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Artwork(
                  title: 'Sin límites',
                  imageUrl: 'https://example.test/b.jpg',
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );

    expect(image.memCacheWidth, isNull);
    expect(image.memCacheHeight, isNull);
    expect(image.httpHeaders, {'User-Agent': xtreamUserAgent});
  });
}
