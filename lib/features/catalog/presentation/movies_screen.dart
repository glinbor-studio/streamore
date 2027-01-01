import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:streamora/app/poster_library_menu.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_home.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/features/catalog/presentation/movie_detail_screen.dart';
import 'package:streamora/features/catalog/presentation/trending_row.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/glass_header.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// Movies: search, category chips and a poster grid, like Series.
class MoviesScreen extends ConsumerWidget {
  /// Creates the screen. `continueWatching` is shown under the filters.
  const new({this.continueWatching, super.key});

  /// Optional section injected by the app (the Continue watching row).
  final Widget? continueWatching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movies = ref.watch(moviesProvider);
    final isM3u = ref.watch(isM3uCatalogProvider);
    return movies.when(
      loading: () => const _MoviesSkeleton(),
      error: (_, _) => ErrorView(
        message: 'No se pudieron cargar las películas.',
        onRetry: () => ref.invalidate(moviesProvider),
      ),
      data: (all) => all.isEmpty
          ? EmptyView(
              message: isM3u
                  ? 'Tu lista no incluye películas.'
                  : 'No hay películas disponibles.',
            )
          : _MoviesContent(all: all, continueWatching: continueWatching),
    );
  }
}

class _MoviesContent extends ConsumerWidget {
  const new({required this.all, this.continueWatching});

  final List<Movie> all;
  final Widget? continueWatching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(movieQueryProvider);
    final notifier = ref.read(movieQueryProvider.notifier);
    final categories =
        ref.watch(movieCategoriesProvider).value ?? const <MediaCategory>[];
    final filtered = ref.watch(filteredMovieGroupsProvider).value ?? const [];

    final shelves = ref.watch(movieShelvesProvider);

    void open(Movie m) => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MovieDetailScreen(movie: m)),
    );

    return CustomScrollView(
      scrollCacheExtent: const ScrollCacheExtent.viewport(1),
      slivers: [
        // Search and the category filter stay pinned, at hand anywhere in
        // the grid; the glass blurs the posters scrolling under them.
        PinnedHeaderSliver(
          child: GlassHeader(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const TopPad(),
                SearchField(
                  initialText: query.text,
                  onChanged: notifier.setText,
                  hint: 'Buscar películas',
                  trailing: DomainCategoryPicker(
                    categories: categories,
                    selectedId: query.categoryId,
                    showingAll: query.browseAll,
                    onSelected: notifier.pickCategory,
                  ),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ),
        if (query.isEmpty) ...[
          if (continueWatching != null)
            SliverToBoxAdapter(child: continueWatching),
          const SliverToBoxAdapter(child: TrendingMoviesRow()),
          SliverList.builder(
            itemCount: shelves.length,
            itemBuilder: (context, i) {
              final shelf = shelves[i];
              return ShelfRow<Movie>(
                shelf: shelf,
                onSeeAll: shelf.categoryId == null
                    ? notifier.browseAll
                    : () => notifier.selectCategory(shelf.categoryId),
                card: (group, width) => catalogPosterCard(
                  title: group.best.title,
                  imageUrl: group.best.posterUrl,
                  year: copiesYear(group.copies),
                  rating: group.best.rating,
                  width: width,
                  onTap: () => open(group.best),
                  onMenu: () => _menu(context, ref, group.best),
                ),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: shellBottomPadding)),
        ] else if (filtered.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyView(
              icon: Icons.search_off,
              message: 'Ninguna película coincide con tu búsqueda.',
              actionLabel: 'Limpiar búsqueda',
              onAction: () => notifier
                ..setText('')
                ..selectCategory(null),
            ),
          )
        else ...[
          SliverToBoxAdapter(
            child: CatalogGridTitle(
              catalogGridTitle(
                all: 'Todas las películas',
                searching: query.text.trim().isNotEmpty,
                category: categoryLabelOf(categories, query.categoryId),
              ),
            ),
          ),
          PosterGrid(
            top: 12,
            itemCount: filtered.length,
            itemBuilder: (_, i) {
              final group = filtered[i];
              final m = group.best;
              return catalogPosterCard(
                title: m.title,
                imageUrl: m.posterUrl,
                year: copiesYear(group.copies),
                rating: m.rating,
                onTap: () => open(m),
                onMenu: () => _menu(context, ref, m),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _MoviesSkeleton extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      effect: const ShimmerEffect(
        baseColor: AppColors.surfaceHigh,
        highlightColor: AppColors.surface,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 124, 16, 16),
          gridDelegate: posterGridDelegate(constraints.maxWidth),
          itemCount: 12,
          itemBuilder: (_, _) => PosterCard(
            title: 'Cargando título',
            subtitle: '2024',
            onTap: () {},
          ),
        ),
      ),
    );
  }
}

/// The My list options of [item], from its poster.
void _menu(BuildContext context, WidgetRef ref, Movie item) => unawaited(
  showPosterLibraryMenu(
    context,
    ref,
    kind: LibraryKind.movie,
    id: item.id,
    title: cleanTitle(item.title),
  ),
);
