import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/features/catalog/presentation/playback_targets.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// One home row of a catalog section, with "Ver todo" on its title line.
class ShelfRow<T> extends StatelessWidget {
  /// Creates the row.
  const new({
    required this.shelf,
    required this.card,
    required this.onSeeAll,
    super.key,
  });

  /// Title, category and titles of the row.
  final CatalogShelf<T> shelf;

  /// Builds the card of one title at the given width.
  final Widget Function(CopyGroup<T> group, double width) card;

  /// Opens everything the row previews.
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) => PosterRow(
    title: shelf.title,
    itemCount: shelf.items.length,
    itemBuilder: (_, i, width) => card(shelf.items[i], width),
    trailingAtEnd: true,
    trailing: TextButton(
      key: Key(
        shelf.categoryId == null
            ? 'see-all-recent'
            : 'see-all-${shelf.categoryId}',
      ),
      onPressed: onSeeAll,
      child: const Text('Ver todo'),
    ),
  );
}

/// Height of a featured banner: tall on big screens, never more than
/// about half of a short one (a phone held sideways) so rows show too.
double heroHeight(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  final preferred = size.width >= desktopBreakpoint ? 440.0 : 380.0;
  return math.min(preferred, math.max(220, size.height * 0.55));
}

/// Featured movie at the top of the Movies home, with its backdrop.
class FeaturedMovieHero extends ConsumerWidget {
  /// Creates the banner for [movie]; [onInfo] opens its page.
  const new({required this.movie, required this.onInfo, super.key});

  /// The featured movie (its best copy).
  final Movie movie;

  /// Opens the movie page.
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(movieDetailProvider(movie)).value;
    return HeroBanner(
      key: const Key('featured-hero'),
      title: cleanTitle(movie.title),
      imageUrl: detail?.backdropUrl ?? movie.posterUrl,
      meta: posterSubtitle(
        year: movie.year ?? yearInTitle(movie.title),
        rating: movie.rating,
      ),
      plot: detail?.plot ?? movie.plot,
      height: heroHeight(context),
      onPlay: () => play(
        context,
        movieTarget(ref.read(catalogRepositoryProvider), movie),
      ),
      onInfo: onInfo,
    );
  }
}

/// Featured series at the top of the Series home.
class FeaturedSeriesHero extends StatelessWidget {
  /// Creates the banner for [series]; [onInfo] opens its page.
  const new({required this.series, required this.onInfo, super.key});

  /// The featured series (its best copy).
  final Series series;

  /// Opens the series page (episodes are picked there).
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    return HeroBanner(
      key: const Key('featured-hero'),
      title: cleanTitle(series.title),
      imageUrl: series.backdropUrl ?? series.coverUrl,
      meta: posterSubtitle(
        year: series.year ?? yearInTitle(series.title),
        rating: series.rating,
      ),
      plot: series.plot,
      height: heroHeight(context),
      onPlay: onInfo,
      onInfo: onInfo,
    );
  }
}
