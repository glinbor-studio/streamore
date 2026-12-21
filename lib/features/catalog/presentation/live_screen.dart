import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:streamora/features/catalog/domain/channel_prefs.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/live_categories.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/catalog/presentation/playback_targets.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/glass_header.dart';
import 'package:streamora/shared/widgets/layout.dart';
import 'package:streamora/shared/widgets/selector_tile.dart';
import 'package:streamora/shared/widgets/undo_snackbar.dart';

/// Live TV: category chips, search and a channel grid.
class LiveScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(liveChannelsProvider);
    return all.when(
      loading: () => Skeletonizer(
        effect: const ShimmerEffect(
          baseColor: AppColors.surfaceHigh,
          highlightColor: AppColors.surface,
        ),
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 124, 16, 16),
          gridDelegate: channelGridDelegateFor(context),
          itemCount: 12,
          itemBuilder: (_, _) =>
              ChannelCard(title: 'Cargando canal', onTap: () {}),
        ),
      ),
      error: (_, _) => ErrorView(
        message: 'No se pudieron cargar los canales.',
        onRetry: () => ref.invalidate(liveChannelsProvider),
      ),
      data: (items) => items.isEmpty
          ? const EmptyView(message: 'No hay canales disponibles.')
          : const _LiveContent(),
    );
  }
}

class _LiveContent extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(liveQueryProvider);
    final notifier = ref.read(liveQueryProvider.notifier);
    final categories = sportsFirst(
      ref.watch(liveCategoriesProvider).value ?? const <MediaCategory>[],
    );
    final filtered = ref.watch(filteredLiveGroupsProvider).value ?? const [];
    final all = ref.watch(liveChannelsProvider).value ?? const [];
    final prefs = ref.watch(channelPrefsProvider).value ?? const ChannelPrefs();
    final prefsNotifier = ref.read(channelPrefsProvider.notifier);
    final byId = {for (final c in all) c.id: c};
    List<LiveChannel> pick(List<int> ids) => [for (final id in ids) ?byId[id]];
    final favorites = pick(prefs.favorites);
    final recent = pick(prefs.recent);

    void watch(LiveChannel c) {
      unawaited(prefsNotifier.markWatched(c.id));
      play(context, liveTarget(ref.read(catalogRepositoryProvider), c));
    }

    void removeRecent(LiveChannel c) {
      final before = prefs.recent;
      unawaited(prefsNotifier.removeRecent(c.id));
      showUndoSnackBar(
        ScaffoldMessenger.maybeOf(context),
        message: 'Quitado de Vistos hace poco',
        onUndo: () => prefsNotifier.restoreRecent(before),
      );
    }

    Widget card(
      LiveChannel c, {
      List<LiveChannel> copies = const [],
      bool removable = false,
    }) => ChannelCard(
      title: cleanTitle(c.title),
      logoUrl: c.logoUrl,
      badge: qualityOfTitle(c.title)?.label,
      isFavorite: prefs.isFavorite(c.id),
      favoriteKey: Key('favorite-${c.id}'),
      onToggleFavorite: () => prefsNotifier.toggleFavorite(c.id),
      onRemove: removable ? () => removeRecent(c) : null,
      removeKey: Key('recent-remove-${c.id}'),
      onTap: () => watch(c),
      onLongPress: copies.length < 2
          ? null
          : () => unawaited(_pickQuality(context, copies, watch)),
    );

    return CustomScrollView(
      slivers: [
        // Search and the category filter stay at hand while zapping
        // through the grid.
        PinnedHeaderSliver(
          child: GlassHeader(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const TopPad(),
                SearchField(
                  initialText: query.text,
                  onChanged: notifier.setText,
                  hint: 'Buscar canales',
                  trailing: DomainCategoryPicker(
                    categories: categories,
                    selectedId: query.categoryId,
                    onSelected: notifier.selectCategory,
                  ),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ),
        if (query.isEmpty) ...[
          if (favorites.isNotEmpty)
            SliverToBoxAdapter(
              child: _ChannelRow(
                title: 'Favoritos',
                channels: favorites,
                card: card,
              ),
            ),
          if (recent.isNotEmpty)
            SliverToBoxAdapter(
              child: _ChannelRow(
                title: 'Vistos hace poco',
                channels: recent,
                card: (c) => card(c, removable: true),
              ),
            ),
        ],
        if (filtered.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyView(
              icon: Icons.search_off,
              message: 'Ningún canal coincide con tu búsqueda.',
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
                all: 'Todos los canales',
                searching: query.text.trim().isNotEmpty,
                category: categoryLabelOf(categories, query.categoryId),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, shellBottomPadding),
            sliver: SliverGrid.builder(
              gridDelegate: channelGridDelegateFor(context),
              itemCount: filtered.length,
              itemBuilder: (context, i) =>
                  card(filtered[i].best, copies: filtered[i].copies),
            ),
          ),
        ],
      ],
    );
  }
}

/// Lets the user pick one of a channel's [copies] and plays it.
///
/// Same selector tiles as Categorías, on the navy sheet from the theme; the
/// best copy (first) is checked, as it is the one a plain tap plays.
Future<void> _pickQuality(
  BuildContext context,
  List<LiveChannel> copies,
  void Function(LiveChannel channel) watch,
) async {
  final labels = qualityLabels([for (final c in copies) c.title]);
  final picked = await showModalBottomSheet<LiveChannel>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SelectorSheetHeader(title: cleanTitle(copies.first.title)),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              itemCount: copies.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => SelectorTile(
                key: Key('channel-quality-${copies[i].id}'),
                icon: Icons.play_circle_outline,
                label: labels[i],
                subtitle: copies[i].title,
                selected: i == 0,
                onTap: () => Navigator.of(context).pop(copies[i]),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  if (picked != null) watch(picked);
}

/// A titled horizontal row of channel cards sized like the grid cells.
class _ChannelRow extends StatelessWidget {
  const new({required this.title, required this.channels, required this.card});

  final String title;
  final List<LiveChannel> channels;
  final Widget Function(LiveChannel channel) card;

  @override
  Widget build(BuildContext context) {
    final extent = channelGridExtent(MediaQuery.sizeOf(context).width);
    return LayoutBuilder(
      key: Key('channel-row-$title'),
      builder: (context, constraints) {
        final inner = constraints.maxWidth - 32;
        final columns = ((inner + 12) / (extent + 12)).ceil().clamp(1, 99);
        // Like a grid cell, but small enough on a phone that the next card
        // peeks in and says the row scrolls.
        final width = math.min(
          (inner - 12 * (columns - 1)) / columns,
          (inner - 24) / 2.5,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CatalogGridTitle(title),
            const SizedBox(height: 12),
            SizedBox(
              height: width / 1.25,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: channels.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) =>
                    SizedBox(width: width, child: card(channels[i])),
              ),
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}
