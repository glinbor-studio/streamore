import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/features/catalog/presentation/movie_detail_screen.dart';
import 'package:streamora/features/catalog/presentation/series_detail_screen.dart';
import 'package:streamora/shared/theme/app_theme.dart';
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
    final movies = ref.watch(trendingMoviesProvider).value ?? const <Movie>[];
    return _TrendingRow(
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
    final series = ref.watch(trendingSeriesProvider).value ?? const <Series>[];
    return _TrendingRow(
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
  const new({required this.count, required this.card});

  final int count;
  final Widget Function(int index, double width) card;

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();
    return PosterRow(
      key: const Key('trending-row'),
      title: 'Tendencias',
      itemCount: count,
      itemBuilder: (_, i, width) => Stack(
        children: [
          card(i, width),
          // Its place in the weekly list: solid white with a dark outline so
          // it reads on any poster, in the bottom corner clear of the badge.
          Positioned(
            left: 8,
            top: width * 1.5 - width * 0.36 - 6,
            child: IgnorePointer(child: _Rank(i + 1, size: width * 0.36)),
          ),
        ],
      ),
      trailing: Tooltip(
        message: 'Tendencias semanales de TMDB',
        child: TextButton(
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
    );
    return Stack(
      children: [
        Text(
          '$place',
          style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4
              ..color = const Color(0xE6050A12),
          ),
        ),
        Text(
          '$place',
          key: Key('trending-rank-$place'),
          style: style.copyWith(
            color: AppColors.text,
            shadows: const [Shadow(color: Color(0x99000000), blurRadius: 10)],
          ),
        ),
      ],
    );
  }
}
