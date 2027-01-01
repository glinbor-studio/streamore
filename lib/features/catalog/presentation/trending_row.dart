import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/features/catalog/presentation/movie_detail_screen.dart';
import 'package:streamora/features/catalog/presentation/series_detail_screen.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// Notice TMDB asks every app using its API to show.
const tmdbNotice =
    'Streamore usa la API de TMDB, pero no está respaldado ni certificado '
    'por TMDB.';

/// Official TMDB logo (blue, short), as TMDB asks apps to show it. Kept
/// small so it is less prominent than the app's own brand, as its terms
/// require.
class TmdbLogo extends StatelessWidget {
  /// Creates the logo at [height] logical pixels.
  const new({this.height = 12, super.key});

  /// Logo height.
  final double height;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/tmdb/tmdb_logo_short.svg',
    height: height,
    semanticsLabel: 'TMDB',
  );
}

/// "Tendencias" row of movies: catalog titles trending on TMDB this week.
class TrendingMoviesRow extends ConsumerWidget {
  /// Creates the row. It hides itself when nothing matches.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(trendingMoviesProvider);
    final movies = state.value ?? const <Movie>[];
    return _TrendingRow(
      // No source (no token, Demo Mode) means no row and no skeleton.
      // A catalog refresh keeps the current row instead of the skeleton.
      loading:
          state.isLoading &&
          !state.hasValue &&
          ref.watch(trendingSourceProvider) != null,
      count: movies.length,
      card: (i, width) {
        final m = movies[i];
        return catalogPosterCard(
          title: m.title,
          imageUrl: m.posterUrl,
          width: width,
          year: m.year,
          rating: m.rating,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => MovieDetailScreen(movie: m),
            ),
          ),
        );
      },
    );
  }
}

/// "Tendencias" row of series: catalog shows trending on TMDB this week.
class TrendingSeriesRow extends ConsumerWidget {
  /// Creates the row. It hides itself when nothing matches.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(trendingSeriesProvider);
    final series = state.value ?? const <Series>[];
    return _TrendingRow(
      // A catalog refresh keeps the current row instead of the skeleton.
      loading:
          state.isLoading &&
          !state.hasValue &&
          ref.watch(trendingSourceProvider) != null,
      count: series.length,
      card: (i, width) {
        final s = series[i];
        return catalogPosterCard(
          title: s.title,
          imageUrl: s.coverUrl,
          width: width,
          year: s.year,
          rating: s.rating,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SeriesDetailScreen(series: s),
            ),
          ),
        );
      },
    );
  }
}

class _TrendingRow extends StatelessWidget {
  const new({required this.loading, required this.count, required this.card});

  /// Whether trending is still loading: the row's height is reserved with
  /// a skeleton so the shelves below do not jump when it arrives.
  final bool loading;
  final int count;
  final Widget Function(int index, double width) card;

  @override
  Widget build(BuildContext context) {
    // Fade the real row in over the skeleton; both share the row height,
    // so nothing below moves either way.
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: loading
          ? const _TrendingSkeleton(key: Key('trending-row-skeleton'))
          : count == 0
          ? const SizedBox.shrink()
          : _row(context),
    );
  }

  Widget _row(BuildContext context) {
    return PosterRow(
      key: const Key('trending-row'),
      title: 'Tendencias',
      itemCount: count,
      // Netflix style: a tall outlined number beside each poster, so the
      // artwork stays uncovered. Two-digit places get a wider gutter.
      itemBuilder: (_, i, width) {
        final place = i + 1;
        final gutter = width * (place < 10 ? 0.5 : 0.85);
        final size = width * 0.82;
        // The arrow keys bring the focused card into view; back to the
        // left that left its place out, beside the card.
        return Builder(
          builder: (item) => Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onFocusChange: (focused) {
              if (!focused ||
                  FocusManager.instance.highlightMode !=
                      FocusHighlightMode.traditional) {
                return;
              }
              Scrollable.ensureVisible(
                item,
                alignmentPolicy:
                    ScrollPositionAlignmentPolicy.keepVisibleAtStart,
              );
            },
            child: _place(i, place, gutter, size, width),
          ),
        );
      },
      trailing: Tooltip(
        message: 'Tendencias semanales de TMDB',
        child: TextButton(
          clipBehavior: Clip.none,
          key: const Key('tmdb-attribution'),
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 40),
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Tendencias de TMDB'),
              content: const Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TmdbLogo(height: 20),
                  SizedBox(height: 16),
                  Text(
                    'La fila «Tendencias» muestra los títulos de tu catálogo '
                    'que están en la lista semanal de tendencias de TMDB '
                    '(themoviedb.org).\n\n$tmdbNotice',
                  ),
                ],
              ),
              actions: [
                TextButton(
                  clipBehavior: Clip.none,
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cerrar'),
                ),
              ],
            ),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TmdbLogo(),
              SizedBox(width: 6),
              Icon(Icons.info_outline, size: 16, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }

  /// Place [place] beside the card at [i].
  Widget _place(int i, int place, double gutter, double size, double width) {
    return SizedBox(
      width: gutter + width,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            width: gutter + width * 0.08,
            top: width * 1.5 - size,
            height: size,
            child: IgnorePointer(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomRight,
                child: _Rank(place, size: size),
              ),
            ),
          ),
          Positioned(
            left: gutter,
            top: 0,
            bottom: 0,
            width: width,
            child: card(i, width),
          ),
        ],
      ),
    );
  }
}

/// Placeholder with the trending row's exact height while it loads.
class _TrendingSkeleton extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      effect: const ShimmerEffect(
        baseColor: AppColors.surfaceHigh,
        highlightColor: AppColors.surface,
      ),
      child: PosterRow(
        title: 'Tendencias',
        itemCount: 6,
        itemBuilder: (_, _, width) => PosterCard(
          title: 'Cargando título',
          subtitle: '2024',
          width: width,
          onTap: () {},
        ),
        // Same footprint as the TMDB attribution button of the real row,
        // so both rows are exactly as tall.
        trailing: const SizedBox(width: 48, height: 48),
      ),
    );
  }
}

class _Rank extends StatelessWidget {
  const new(this.place, {required this.size});

  final int place;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      height: 1,
      letterSpacing: -size * 0.08,
    );
    // Dark fill with a light outline, as on Netflix: it reads clearly on the
    // dark background without competing with the posters.
    return Stack(
      children: [
        Text(
          '$place',
          key: Key('trending-rank-$place'),
          style: style.copyWith(color: AppColors.background),
        ),
        Text(
          '$place',
          style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}
