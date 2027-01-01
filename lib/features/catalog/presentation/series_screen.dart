import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:streamora/app/continue_watching.dart';
import 'package:streamora/app/poster_library_menu.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_home.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/features/catalog/presentation/series_detail_screen.dart';
import 'package:streamora/features/catalog/presentation/trending_row.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/glass_header.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// Series catalog: category chips, search and a poster grid.
class SeriesScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(seriesListProvider);
    final isM3u = ref.watch(isM3uCatalogProvider);
    return all.when(
      loading: () => const _SeriesSkeleton(),
      error: (_, _) => ErrorView(
        message: 'No se pudieron cargar las series.',
        onRetry: () => ref.invalidate(seriesListProvider),
      ),
      data: (items) => items.isEmpty
          ? EmptyView(
              message: isM3u
                  ? 'Tu lista no incluye series.'
                  : 'No hay series disponibles.',
            )
          : const _SeriesContent(),
    );
  }
}

class _SeriesContent extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(seriesQueryProvider);
    final notifier = ref.read(seriesQueryProvider.notifier);
    final categories =
        ref.watch(seriesCategoriesProvider).value ?? const <MediaCategory>[];
    final filtered = ref.watch(filteredSeriesGroupsProvider).value ?? const [];
    final shelves = ref.watch(seriesShelvesProvider);

    void open(Series s) => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SeriesDetailScreen(series: s)),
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
                  hint: 'Buscar series',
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
          const SliverToBoxAdapter(
            child: ContinueWatchingSection(kind: PlaybackKind.episode),
          ),
          const SliverToBoxAdapter(child: TrendingSeriesRow()),
          SliverList.builder(
            itemCount: shelves.length,
            itemBuilder: (context, i) {
              final shelf = shelves[i];
              return ShelfRow<Series>(
                shelf: shelf,
                onSeeAll: shelf.categoryId == null
                    ? notifier.browseAll
                    : () => notifier.selectCategory(shelf.categoryId),
                card: (group, width) => catalogPosterCard(
                  title: group.best.title,
                  imageUrl: group.best.coverUrl,
                  year: seriesCopiesYear(group.copies),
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
              message: 'Ninguna serie coincide con tu búsqueda.',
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
                all: 'Todas las series',
                searching: query.text.trim().isNotEmpty,
                category: categoryLabelOf(categories, query.categoryId),
              ),
            ),
          ),
          PosterGrid(
            top: 12,
            itemCount: filtered.length,
            itemBuilder: (context, i) {
              final group = filtered[i];
              final s = group.best;
              return catalogPosterCard(
                title: s.title,
                imageUrl: s.coverUrl,
                year: seriesCopiesYear(group.copies),
                rating: s.rating,
                onTap: () => open(s),
                onMenu: () => _menu(context, ref, s),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _SeriesSkeleton extends StatelessWidget {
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
void _menu(BuildContext context, WidgetRef ref, Series item) => unawaited(
  showPosterLibraryMenu(
    context,
    ref,
    kind: LibraryKind.series,
    id: item.id,
    title: cleanTitle(item.title),
  ),
);
