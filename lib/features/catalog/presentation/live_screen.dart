import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:streamora/features/catalog/domain/catalog_query.dart';
import 'package:streamora/features/catalog/domain/channel_prefs.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/epg_grid.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/catalog/domain/live_categories.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/programme_reminder.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/catalog/presentation/epg_guide_grid.dart';
import 'package:streamora/features/catalog/presentation/hide_live_categories_sheet.dart';
import 'package:streamora/features/catalog/presentation/playback_targets.dart';
import 'package:streamora/features/catalog/presentation/programme_reminders.dart';
import 'package:streamora/features/catalog/presentation/programme_reminders_sheet.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/card_row.dart';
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
    // Start the guide download alongside the channels; the grid never
    // waits for it.
    ref
      ..watch(epgGuideProvider)
      ..listen(epgGuideProvider, (previous, next) {
        // The provider also ticks every minute with the same guide.
        final guide = next.value?.guide;
        if (guide == null || identical(guide, previous?.value?.guide)) return;
        unawaited(
          ref.read(programmeRemindersProvider.notifier).followSchedule(guide),
        );
      });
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

class _LiveContent extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_LiveContent> createState() => _LiveContentState();
}

class _LiveContentState extends ConsumerState<_LiveContent> {
  /// Whether the programme guide replaces the channel grid. Both
  /// views stay alive in an IndexedStack, so switching keeps the
  /// category, the search and each view's scroll position.
  bool _guide = false;

  /// Adds the reminder of [programme], or removes [existing].
  Future<void> _toggleReminder(
    LiveChannel channel,
    EpgProgramme programme,
    ProgrammeReminder? existing,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final notifier = ref.read(programmeRemindersProvider.notifier);
    if (existing != null) {
      await notifier.remove(existing);
      showUndoSnackBar(
        messenger,
        message: 'Recordatorio quitado',
        onUndo: () => notifier.restore(existing),
      );
      return;
    }
    final alarms = ref.read(programmeReminderAlarmsProvider);
    final reminder = await notifier.add(channel, programme);
    final allowed = await alarms.requestPermission();
    if (alarms.worksInBackground &&
        allowed &&
        await alarms.shouldAskExact() &&
        mounted) {
      await _explainExactAlarms(context, alarms);
    }
    final at = reminder.notifyAt.isBefore(reminder.start)
        ? 'Te avisaremos a las ${epgClock(reminder.notifyAt)} y al empezar'
        : 'Te avisaremos al empezar, a las ${epgClock(reminder.start)}';
    showUndoSnackBar(
      messenger,
      // Say it when the notice needs the app to be open.
      message: alarms.worksInBackground && allowed
          ? at
          : '$at si tienes Streamore abierta',
      onUndo: () => notifier.remove(reminder),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(liveQueryProvider);
    final notifier = ref.read(liveQueryProvider.notifier);
    final allCategories = sportsFirst(
      ref.watch(liveCategoriesProvider).value ?? const <MediaCategory>[],
    );
    final hidden =
        ref.watch(hiddenLiveCategoriesProvider).value ??
        const HiddenLiveCategories();
    final hiddenNotifier = ref.read(hiddenLiveCategoriesProvider.notifier);
    // The picker only offers visible categories; the panel gets them
    // all. Hiding the selected one returns the filter to «Todas».
    final categories = hidden.visibleOf(allCategories);
    final hiddenCount = allCategories
        .where((c) => hidden.isHidden(c.id))
        .length;
    final effectiveQuery = effectiveLiveQuery(query, hidden);

    void openHideCategories() {
      unawaited(
        showHideLiveCategoriesSheet(
          context,
          categories: allCategories,
          onVisibilityChanged: (id, {required visible}) {
            if (!visible && query.categoryId == id) {
              notifier.clearCategory();
            }
          },
        ),
      );
    }

    final filtered = ref.watch(filteredLiveGroupsProvider).value ?? const [];
    final all = ref.watch(liveChannelsProvider).value ?? const [];
    final prefs = ref.watch(channelPrefsProvider).value ?? const ChannelPrefs();
    final epg = ref.watch(epgGuideProvider).value;
    final guide = epg?.guide;
    final now = epg?.now ?? clock.now();
    final prefsNotifier = ref.read(channelPrefsProvider.notifier);
    // Favourites and recent channels are groups, not copies: one card
    // per channel even when several qualities were starred or watched.
    final allGroups =
        ref.watch(liveGroupsProvider).value ??
        groupChannelCopies(all, titleOf: (c) => c.title);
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

    // The copy that last played stably per group represents it on
    // the card and leads the failover trial order. The map is
    // shared with the player targets: confirming or forgetting a
    // copy during playback updates it for the next zap, and the
    // notifier persists it for the next session.
    final rememberedCopyIds = prefs.rememberedCopyIds();
    void onSourceConfirmed(int groupId, int copyId) {
      rememberedCopyIds[groupId] = copyId;
      unawaited(prefsNotifier.rememberCopy(groupId, copyId));
    }

    void onSourceForgotten(int groupId, int copyId) {
      if (rememberedCopyIds[groupId] == copyId) {
        rememberedCopyIds.remove(groupId);
      }
      unawaited(prefsNotifier.forgetCopy(groupId, copyId));
    }

    LiveChannel representativeOf(CopyGroup<LiveChannel> group) {
      final rememberedId = rememberedCopyIds[group.best.id];
      for (final copy in group.copies) {
        if (copy.id == rememberedId) return copy;
      }
      return group.best;
    }

    void markWatched(LiveChannel c) {
      final group = groupById[c.id];
      unawaited(
        prefsNotifier.markWatchedGroup(c.id, [
          for (final copy in group?.copies ?? [c]) copy.id,
        ]),
      );
    }

    // Zapping walks the list the card sits in, in visible order; the
    // picked copy stands in for its group in that list. A copy
    // chosen in the quality selector is a manual pick and leads
    // the failover trial order.
    void watch(
      LiveChannel c,
      List<CopyGroup<LiveChannel>> source, {
      bool manual = false,
    }) {
      markWatched(c);
      play(
        context,
        liveTarget(
          ref.read(catalogRepositoryProvider),
          c,
          groups: source,
          // The guide already downloaded for the cards, so the
          // player line paints without waiting for another download.
          guide: guide,
          onPlayed: markWatched,
          manual: manual,
          rememberedCopyIds: rememberedCopyIds,
          onSourceConfirmed: onSourceConfirmed,
          onSourceForgotten: onSourceForgotten,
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
      // The remembered copy represents the group when there is
      // one; otherwise the best copy, as always.
      final c = representativeOf(group);
      final copies = group.copies;
      final programme = guide?.currentFor([
        for (final copy in copies) copy.epgChannelId,
      ], now);
      final ids = [for (final copy in copies) copy.id];
      void pick() => unawaited(
        _pickQuality(
          context,
          copies,
          selectedId: c.id,
          (picked) => watch(picked, source, manual: true),
        ),
      );
      return ChannelCard(
        title: cleanTitle(c.title),
        logoUrl: c.logoUrl,
        isFavorite: prefs.isFavoriteGroup(ids),
        favoriteKey: Key('favorite-${c.id}'),
        onToggleFavorite: () => prefsNotifier.toggleFavoriteGroup(ids),
        onRemove: removable ? () => removeRecent(group) : null,
        removeKey: Key('recent-remove-${c.id}'),
        // The chip shows the representative copy's quality (the
        // remembered one when there is one); it only becomes a
        // selector (with the arrow) when there are copies.
        qualityLabel: qualityOfTitle(c.title)?.label ?? 'Estándar',
        qualityKey: Key('quality-${c.id}'),
        onQualityTap: copies.length < 2 ? null : pick,
        programmeLabel: programme?.cardLine,
        programmeProgress: programme?.progressAt(now),
        onTap: () => watch(c, source),
        onLongPress: copies.length < 2 ? null : pick,
      );
    }

    // The guide of a copy group: the first copy with a programme
    // running wins, then the first with anything upcoming, then
    // the first with any guide at all.
    List<EpgProgramme> programmesOf(CopyGroup<LiveChannel> group) {
      final candidates = [
        for (final copy in group.copies)
          guide?.programmesFor([copy.epgChannelId]) ?? const <EpgProgramme>[],
      ];
      for (final candidate in candidates) {
        if (candidate.any((programme) => programme.isOnAt(now))) {
          return candidate;
        }
      }
      for (final candidate in candidates) {
        if (candidate.any((programme) => programme.end.isAfter(now))) {
          return candidate;
        }
      }
      for (final candidate in candidates) {
        if (candidate.isNotEmpty) return candidate;
      }
      return const [];
    }

    final guideRows = [
      for (final group in filtered)
        (
          group: group,
          channel: representativeOf(group),
          programmes: programmesOf(group),
        ),
    ];
    final reminders =
        ref.watch(programmeRemindersProvider).value ??
        const <ProgrammeReminder>[];
    // Any copy of the channel counts: the one shown can change.
    ProgrammeReminder? reminderOf(EpgGuideRow row, EpgProgramme programme) {
      for (final reminder in reminders) {
        if (reminder.start.isAtSameMomentAs(programme.start) &&
            row.group.copies.any((copy) => copy.id == reminder.channelId)) {
          return reminder;
        }
      }
      return null;
    }

    final allHidden =
        allCategories.isNotEmpty &&
        categories.isEmpty &&
        effectiveQuery.text.trim().isEmpty;

    return Column(
      children: [
        // Search, the category filter and the Canales | Guía
        // selector stay at hand in both views.
        GlassHeader(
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
                  selectedId: effectiveQuery.categoryId,
                  onSelected: notifier.selectCategory,
                  onHideCategories: openHideCategories,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: _LiveViewSelector(
                      guide: _guide,
                      onChanged: (guide) => setState(() => _guide = guide),
                    ),
                  ),
                ),
              ),
              if (hiddenCount > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: InkWell(
                      key: const Key('hidden-categories-note'),
                      onTap: openHideCategories,
                      borderRadius: BorderRadius.circular(AppRadii.medium),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.visibility_off_outlined,
                              size: 14,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              hiddenCount == 1
                                  ? '1 categoría oculta'
                                  : '$hiddenCount categorías ocultas',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              else
                const SizedBox(height: 4),
            ],
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _guide ? 1 : 0,
            children: [
              // The hidden view keeps its state but stays out of
              // the remote's path, like the shell sections.
              ExcludeFocus(
                excluding: _guide,
                child: CustomScrollView(
                  slivers: [
                    if (effectiveQuery.isEmpty) ...[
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
                      if (allHidden)
                        // Every category hidden: say so and offer
                        // the way back, instead of looking like the
                        // provider lost its channels. Favourites and
                        // recents above keep working as usual.
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 48),
                            child: EmptyView(
                              icon: Icons.visibility_off_outlined,
                              message: 'Todas las categorías están ocultas.',
                              actionLabel: 'Mostrar todas',
                              onAction: () =>
                                  unawaited(hiddenNotifier.showAll()),
                            ),
                          ),
                        )
                      else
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
                            searching: effectiveQuery.text.trim().isNotEmpty,
                            category: categoryLabelOf(
                              categories,
                              effectiveQuery.categoryId,
                            ),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                          16,
                          12,
                          16,
                          shellBottomPadding,
                        ),
                        sliver: SliverGrid.builder(
                          gridDelegate: channelGridDelegateFor(context),
                          itemCount: filtered.length,
                          itemBuilder: (context, i) =>
                              card(filtered[i], filtered),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              ExcludeFocus(
                excluding: !_guide,
                child: EpgGuideGrid(
                  rows: guideRows,
                  now: now,
                  guideLoaded: epg != null,
                  emptyMessage: allHidden
                      ? 'Todas las categorías están ocultas.'
                      : 'Ningún canal coincide con tu búsqueda.',
                  onWatch: (row) => watch(row.channel, filtered),
                  onBackToChannels: () => setState(() => _guide = false),
                  isReminded: (row, programme) =>
                      reminderOf(row, programme) != null,
                  onToggleReminder: (row, programme) => unawaited(
                    _toggleReminder(
                      row.channel,
                      programme,
                      reminderOf(row, programme),
                    ),
                  ),
                  reminderCount: reminders.length,
                  onShowReminders: () =>
                      unawaited(showProgrammeRemindersSheet(context)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Explains why the exact alarm permission helps and opens its settings.
Future<void> _explainExactAlarms(
  BuildContext context,
  ProgrammeReminderAlarms alarms,
) async {
  final open = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Avisos a su hora'),
      content: const Text(
        'Para avisarte justo 5 minutos antes y al empezar, Android '
        'necesita que permitas «Alarmas y recordatorios» a Streamore. '
        'Sin ese permiso los avisos pueden llegar tarde.',
      ),
      actions: [
        TextButton(
          clipBehavior: Clip.none,
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Ahora no'),
        ),
        TextButton(
          clipBehavior: Clip.none,
          key: const Key('exact-alarms-settings'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Abrir ajustes'),
        ),
      ],
    ),
  );
  if (open ?? false) await alarms.openExactSettings();
}

/// Lets the user pick one of a channel's [copies] and plays it.
///
/// Same selector tiles as Categorías, on the sheet from the theme; the
/// representative copy ([selectedId], the remembered one when there
/// is one) is checked, as it is the one a plain tap plays.
Future<void> _pickQuality(
  BuildContext context,
  List<LiveChannel> copies,
  void Function(LiveChannel channel) watch, {
  required int selectedId,
}) async {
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
                selected: copies[i].id == selectedId,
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
              child: CardRow(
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

/// Canales | Guía selector of Live TV, with the solid fill of the
/// navigation on the selected one.
class _LiveViewSelector extends StatelessWidget {
  const new({required this.guide, required this.onChanged});

  final bool guide;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option({
      required String key,
      required IconData icon,
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: Material(
          color: selected ? AppColors.fill : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.medium),
            side: BorderSide(
              color: selected
                  ? AppColors.fill
                  : AppColors.text.withValues(alpha: 0.08),
              width: selected ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key(key),
            onTap: onTap,
            child: SizedBox(
              height: 42,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 19,
                    color: selected ? AppColors.onFill : AppColors.textMuted,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      color: selected ? AppColors.onFill : AppColors.text,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        option(
          key: 'live-view-channels',
          icon: Icons.live_tv_outlined,
          label: 'Canales',
          selected: !guide,
          onTap: () => onChanged(false),
        ),
        const SizedBox(width: 10),
        option(
          key: 'live-view-guide',
          icon: Icons.calendar_view_day_outlined,
          label: 'Guía',
          selected: guide,
          onTap: () => onChanged(true),
        ),
      ],
    );
  }
}
