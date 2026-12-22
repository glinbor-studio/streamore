import 'dart:async';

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
import 'package:streamora/shared/widgets/undo_snackbar.dart';

/// Live TV: category chips, search and a channel grid.
class LiveScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Start the guide download alongside the channels; the grid never
    // waits for it.
    ref.watch(epgGuideProvider);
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
    final epg = ref.watch(epgGuideProvider).value;
    final guide = epg?.guide;
    final now = epg?.now ?? DateTime.now();
    final prefsNotifier = ref.read(channelPrefsProvider.notifier);
    // Favourites and recent channels are groups, not copies: one card
    // per channel even when several qualities were starred or watched.
    final allGroups = groupChannelCopies(all, titleOf: (c) => c.title);
    final groupById = {
      for (final g in allGroups)
        for (final c in g.copies) c.id: g,
    };
    List<CopyGroup<LiveChannel>> pickGroups(List<int> ids) {
      final seen = <CopyGroup<LiveChannel>>{};
      return [
        for (final id in ids)
          if (groupById[id] case final group?)
            if (seen.add(group)) group,
      ];
    }

    final favorites = pickGroups(prefs.favorites);
    final recent = pickGroups(prefs.recent);

    void markWatched(LiveChannel c) {
      final group = groupById[c.id];
      unawaited(
        prefsNotifier.markWatchedGroup(c.id, [
          for (final copy in group?.copies ?? [c]) copy.id,
        ]),
      );
    }

    // Zapping walks the list the card sits in, in visible order; the
    // picked copy stands in for its group in that list.
    void watch(LiveChannel c, List<CopyGroup<LiveChannel>> source) {
      markWatched(c);
      play(
        context,
        liveTarget(
          ref.read(catalogRepositoryProvider),
          c,
          channels: [
            for (final group in source)
              if (group.copies.any((copy) => copy.id == c.id))
                c
              else
                group.best,
          ],
          onPlayed: markWatched,
        ),
      );
    }

    void removeRecent(CopyGroup<LiveChannel> group) {
      final before = prefs.recent;
      unawaited(
        prefsNotifier.removeRecentGroup([
          for (final copy in group.copies) copy.id,
        ]),
      );
      showUndoSnackBar(
        ScaffoldMessenger.maybeOf(context),
        message: 'Quitado de Vistos hace poco',
        onUndo: () => prefsNotifier.restoreRecent(before),
      );
    }

    Widget card(
      CopyGroup<LiveChannel> group,
      List<CopyGroup<LiveChannel>> source, {
      bool removable = false,
    }) {
      final c = group.best;
      final copies = group.copies;
      final programme = guide?.currentFor([
        for (final copy in copies) copy.epgChannelId,
      ], now);
      final ids = [for (final copy in copies) copy.id];
      void pick() => unawaited(
        _pickQuality(context, copies, (picked) => watch(picked, source)),
      );
      return ChannelCard(
        title: cleanTitle(c.title),
        logoUrl: c.logoUrl,
        isFavorite: prefs.isFavoriteGroup(ids),
        favoriteKey: Key('favorite-${c.id}'),
        onToggleFavorite: () => prefsNotifier.toggleFavoriteGroup(ids),
        onRemove: removable ? () => removeRecent(group) : null,
        removeKey: Key('recent-remove-${c.id}'),
        // The chip always shows the best copy's quality; it only
        // becomes a selector (with the arrow) when there are copies.
        qualityLabel: qualityOfTitle(c.title)?.label ?? 'Estándar',
        qualityKey: Key('quality-${c.id}'),
        onQualityTap: copies.length < 2 ? null : pick,
        programmeLabel: programme?.cardLine,
        programmeProgress: programme?.progressAt(now),
        onTap: () => watch(c, source),
        onLongPress: copies.length < 2 ? null : pick,
      );
    }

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
                groups: favorites,
                card: (g) => card(g, favorites),
              ),
            ),
          if (recent.isNotEmpty)
            SliverToBoxAdapter(
              child: _ChannelRow(
                title: 'Vistos hace poco',
                groups: recent,
                card: (g) => card(g, recent, removable: true),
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
              itemBuilder: (context, i) => card(filtered[i], filtered),
            ),
          ),
        ],
      ],
    );
  }
}

/// Lets the user pick one of a channel's [copies] and plays it.
Future<void> _pickQuality(
  BuildContext context,
  List<LiveChannel> copies,
  void Function(LiveChannel channel) watch,
) async {
  final labels = qualityLabels([for (final c in copies) c.title]);
  final picked = await showModalBottomSheet<LiveChannel>(
    context: context,
    showDragHandle: true,
    // Same dark blue sheet as Categorías/Ordenar, never black.
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              cleanTitle(copies.first.title),
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          for (final (i, c) in copies.indexed)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: _QualityOption(
                key: Key('channel-quality-${c.id}'),
                label: labels[i],
                subtitle: c.title,
                // Copies arrive best first; that is the chosen one.
                selected: i == 0,
                onTap: () => Navigator.of(context).pop(c),
              ),
            ),
          const SizedBox(height: 10),
        ],
      ),
    ),
  );
  if (picked != null) watch(picked);
}

/// One quality choice, styled like a category tile: bordered card,
/// accent fill and a check on the chosen one.
class _QualityOption extends StatelessWidget {
  const new({
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.accent.withValues(alpha: 0.18)
          : AppColors.surfaceHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected
              ? AppColors.accent
              : AppColors.text.withValues(alpha: 0.08),
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              const Icon(Icons.play_circle_outline, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: AppColors.text,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                const Icon(Icons.check, size: 18, color: AppColors.accent),
            ],
          ),
        ),
      ),
    );
  }
}

/// A titled horizontal row of channel cards sized like the grid cells.
class _ChannelRow extends StatelessWidget {
  const new({required this.title, required this.groups, required this.card});

  final String title;
  final List<CopyGroup<LiveChannel>> groups;
  final Widget Function(CopyGroup<LiveChannel> group) card;

  @override
  Widget build(BuildContext context) {
    final extent = channelGridExtent(MediaQuery.sizeOf(context).width);
    return LayoutBuilder(
      key: Key('channel-row-$title'),
      builder: (context, constraints) {
        final inner = constraints.maxWidth - 32;
        final columns = ((inner + 12) / (extent + 12)).ceil().clamp(1, 99);
        // Exactly a grid cell, like the rows in series: smaller cards
        // made the star, the cross and the quality chip overlap.
        final width = (inner - 12 * (columns - 1)) / columns;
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
                itemCount: groups.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) =>
                    SizedBox(width: width, child: card(groups[i])),
              ),
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}
