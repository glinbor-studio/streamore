import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/playback_targets.dart';
import 'package:streamora/features/catalog/presentation/series_detail_screen.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/features/player/presentation/player_screen.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/layout.dart';
import 'package:streamora/shared/widgets/undo_snackbar.dart';

/// Identity of a "continue watching" card: a series, or a single title.
String _cardKey(WatchProgress p) =>
    p.kind == PlaybackKind.episode && p.seriesId != null
    ? 'series:${p.seriesId}'
    : p.key;

/// Filters saved progress to the kind shown in a given catalog tab.
///
/// Keeps only the most recent episode of each series, most recent first.
List<WatchProgress> continueWatchingFor(
  Iterable<WatchProgress> progress,
  PlaybackKind? kind,
) {
  final latest = <String, WatchProgress>{};
  for (final p in progress.where((p) => kind == null || p.kind == kind)) {
    final current = latest[_cardKey(p)];
    if (current == null || p.updatedAtMs > current.updatedAtMs) {
      latest[_cardKey(p)] = p;
    }
  }
  return latest.values.toList()
    ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
}

/// Short line under an episode card: the season and episode code only, since
/// the title already names the series.
String? continueEpisodeSubtitle(String? subtitle) =>
    subtitle?.split(' · ').first;

/// Storage keys to delete when [entry] is dismissed from the row.
///
/// Dismissing a series clears all its episodes, otherwise the previous
/// episode would take its place in the row.
List<String> progressKeysToClear(
  Iterable<WatchProgress> all,
  WatchProgress entry,
) => [
  for (final p in all)
    if (_cardKey(p) == _cardKey(entry)) p.key,
];

/// "Continue watching" row. Lives in the app layer because it combines the
/// player's progress with the catalog.
class ContinueWatchingSection extends ConsumerWidget {
  /// Creates the section for [kind], or for all kinds when null.
  const new({this.kind, super.key});

  /// Only show progress of this kind; null shows movies and episodes.
  final PlaybackKind? kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = continueWatchingFor(
      ref.watch(continueWatchingProvider).value ?? const [],
      kind,
    );
    if (progress.isEmpty) return const SizedBox.shrink();
    final movies = ref.watch(moviesProvider).value ?? const <Movie>[];
    final hasEpisodes = progress.any((p) => p.kind == PlaybackKind.episode);
    final series = hasEpisodes
        ? ref.watch(seriesListProvider).value ?? const <Series>[]
        : const <Series>[];

    final messenger = ScaffoldMessenger.maybeOf(context);

    Future<void> remove(WatchProgress entry) async {
      final repo = ref.read(progressRepositoryProvider);
      final all = await repo.all();
      final keys = progressKeysToClear(all, entry);
      final removed = [
        for (final p in all)
          if (keys.contains(p.key)) p,
      ];
      for (final key in keys) {
        await repo.remove(key);
      }
      ref.invalidate(continueWatchingProvider);
      showUndoSnackBar(
        messenger,
        message: 'Quitado de Seguir viendo',
        onUndo: () async {
          for (final p in removed) {
            await repo.save(p);
          }
          ref.invalidate(continueWatchingProvider);
        },
      );
    }

    final cards = <Widget Function(double width)>[];
    for (final p in progress) {
      switch (p.kind) {
        case PlaybackKind.movie:
          final movie = movies.where((m) => m.id == p.id).firstOrNull;
          if (movie == null) continue;
          cards.add(
            (width) => PosterCard(
              width: width,
              title: cleanTitle(movie.title),
              imageUrl: movie.posterUrl,
              subtitle: 'Reanudar',
              progress: p.fraction,
              onTap: () => play(
                context,
                movieTarget(ref.read(catalogRepositoryProvider), movie),
              ),
              onRemove: () => remove(p),
            ),
          );
        case PlaybackKind.episode:
          final show = series.where((s) => s.id == p.seriesId).firstOrNull;
          if (show == null) continue;
          cards.add(
            (width) => _ContinueEpisodeCard(
              width: width,
              progress: p,
              show: show,
              onRemove: () => remove(p),
            ),
          );
        case PlaybackKind.live:
          break;
      }
    }
    if (cards.isEmpty) return const SizedBox.shrink();
    return PosterRow(
      title: 'Seguir viendo',
      itemCount: cards.length,
      itemBuilder: (_, i, width) => cards[i](width),
    );
  }
}

class _ContinueEpisodeCard extends ConsumerWidget {
  const new({
    required this.width,
    required this.progress,
    required this.show,
    required this.onRemove,
  });

  final double width;
  final WatchProgress progress;
  final Series show;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(seriesDetailProvider(show)).value;
    final episode = detail == null
        ? null
        : [for (final s in detail.seasons) ...?detail.episodesBySeason[s]]
              .where((e) => e.id == progress.id)
              .firstOrNull;

    return PosterCard(
      width: width,
      title: cleanTitle(show.title),
      imageUrl: show.coverUrl,
      subtitle: continueEpisodeSubtitle(progress.subtitle),
      progress: progress.fraction,
      onRemove: onRemove,
      onTap: () {
        if (detail == null || episode == null) return;
        final target = episodeTarget(
          ref.read(catalogRepositoryProvider),
          detail,
          episode,
        );
        // Open the series first so "back" from the player returns to it.
        final navigator = Navigator.of(context);
        navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => SeriesDetailScreen(
              series: show,
              onReady: () => navigator.push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => PlayerScreen(target: target),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
