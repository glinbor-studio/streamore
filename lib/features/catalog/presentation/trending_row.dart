import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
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
    final movies = ref.watch(trendingMoviesProvider).value ?? const <Movie>[];
    return _TrendingRow(
      count: movies.length,
      card: (i, width) {
        final m = movies[i];
        return PosterCard(
          title: m.title,
          imageUrl: m.posterUrl,
          width: width,
          subtitle: posterSubtitle(year: m.year, rating: m.rating),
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
        return PosterCard(
          title: s.title,
          imageUrl: s.coverUrl,
          width: width,
          subtitle: posterSubtitle(year: s.year, rating: s.rating),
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
    return Column(
      key: const Key('trending-row'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PosterRow(
          title: 'Tendencias',
          itemCount: count,
          itemBuilder: (_, i, width) => card(i, width),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: TextButton.icon(
            key: const Key('tmdb-attribution'),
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
            icon: const TmdbLogo(),
            label: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Tendencias semanales',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                SizedBox(width: 4),
                Icon(Icons.info_outline, size: 14, color: AppColors.textMuted),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
