import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/download_button.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/episode_status.dart';
import 'package:streamora/app/library_toggle.dart';
import 'package:streamora/app/watched.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/header_image_url.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/media_labels.dart';
import 'package:streamora/features/catalog/domain/next_episode.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/features/catalog/presentation/playback_targets.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/artwork.dart';
import 'package:streamora/shared/widgets/card_row.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/detail_parts.dart';
import 'package:streamora/shared/widgets/expandable_text.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// Series detail with a season selector and 16:9 episode cards.
class SeriesDetailScreen extends ConsumerStatefulWidget {
  /// Creates the screen. [onReady] runs once on the first frame.
  const new({required this.series, this.onReady, super.key});

  /// The series to show.
  final Series series;

  /// Hook for the app layer to open a requested episode after navigation.
  final VoidCallback? onReady;

  @override
  ConsumerState<SeriesDetailScreen> createState() => _SeriesDetailState();
}

class _SeriesDetailState extends ConsumerState<SeriesDetailScreen> {
  int? _season;

  @override
  void initState() {
    super.initState();
    final onReady = widget.onReady;
    if (onReady != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) onReady();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final series = widget.series;
    final copies =
        ref.watch(seriesCopiesProvider).value?[series.id]?.copies ?? [series];
    final detail = ref.watch(seriesDetailProvider(series));
    final watchedKeys = ref.watch(watchedKeysProvider).value ?? <String>{};
    final episodeProgress =
        ref.watch(episodeProgressProvider).value ?? const <String, double>{};
    final watchedRepo = ref.read(watchedRepositoryProvider);
    final isWide = MediaQuery.sizeOf(context).width >= desktopBreakpoint;

    bool isWatched(Episode e) => watchedKeys.contains('episode:${e.id}');

    EpisodeStatus statusOf(Episode e) {
      if (isWatched(e)) return EpisodeStatus.watched;
      if (episodeProgress.containsKey('episode:${e.id}')) {
        return EpisodeStatus.watching;
      }
      return EpisodeStatus.unwatched;
    }

    Future<void> toggleWatched(Episode e) async {
      await watchedRepo.setWatched('episode:${e.id}', !isWatched(e));
      ref.invalidate(watchedKeysProvider);
    }

    final next = nextEpisodeToPlay(
      [
        for (final s in detail.value?.seasons ?? const <int>[])
          ...?detail.value?.episodesBySeason[s],
      ],
      isWatched: isWatched,
      inProgress: (e) => episodeProgress.containsKey('episode:${e.id}'),
    );

    final genres = genreList(series.genre);
    final resume =
        next != null && episodeProgress.containsKey('episode:${next.id}');

    final meta = [
      ?seriesCopiesYear([series, ...copies]),
      ?ratingLabel(series.rating),
    ].join('  ·  ');

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(leading: const DetailBackButton()),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: detailBackdropHeight(context, isWide ? 380 : 280),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Artwork(
                  title: series.title,
                  // Faces sit near the top; a centred crop cut heads off,
                  // above all when the poster stands in for the backdrop.
                  alignment: Alignment.topCenter,
                  imageUrl: headerImageUrl(
                    series.backdropUrl ?? series.coverUrl,
                  ),
                  showTitle: false,
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), AppColors.background],
                      stops: [0.4, 1],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DetailTitle(cleanTitle(series.title)),
                if (copies.length > 1) ...[
                  const SizedBox(height: 14),
                  QualityPicker(
                    labels: qualityLabels([for (final c in copies) c.title]),
                    ids: [for (final c in copies) c.id],
                    selectedId: series.id,
                    // Each copy has its own episodes: open it in place.
                    onSelected: (id) => Navigator.of(context).pushReplacement(
                      PageRouteBuilder<void>(
                        pageBuilder: (_, _, _) => SeriesDetailScreen(
                          series: copies.firstWhere((c) => c.id == id),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(meta, style: const TextStyle(color: AppColors.textMuted)),
                if (genres.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  GenreChips(genres: genres),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (next != null && detail.value != null)
                      FilledButton.icon(
                        key: const Key('series-play'),
                        // A remote lands on Play, not on the back arrow.
                        autofocus: true,
                        onPressed: () => play(
                          context,
                          episodeTarget(
                            ref.read(catalogRepositoryProvider),
                            detail.value!,
                            next,
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow),
                        label: Text(
                          '${resume ? 'Continuar' : 'Reproducir'} '
                          'T${next.season} E${next.number}',
                        ),
                      ),
                    LibraryToggleButton(
                      kind: LibraryKind.series,
                      id: series.id,
                    ),
                  ],
                ),
                if (series.plot != null) ...[
                  const SizedBox(height: 12),
                  ReadableText(
                    child: ExpandableText(
                      series.plot!,
                      style: const TextStyle(height: 1.4),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
              ],
            ),
          ),
          detail.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => SizedBox(
              height: 220,
              child: ErrorView(
                message: 'No se pudieron cargar los episodios.',
                onRetry: () => ref.invalidate(seriesDetailProvider(series)),
              ),
            ),
            data: (d) {
              if (d.seasons.isEmpty) {
                return const SizedBox(
                  height: 160,
                  child: EmptyView(message: 'No hay episodios disponibles.'),
                );
              }
              final selected = d.seasons.contains(_season)
                  ? _season!
                  : d.seasons.first;
              final episodes = d.episodesBySeason[selected] ?? const [];
              final allEpisodes = [
                for (final s in d.seasons) ...?d.episodesBySeason[s],
              ];
              final allWatched =
                  allEpisodes.isNotEmpty && allEpisodes.every(isWatched);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        if (allWatched)
                          const Chip(
                            key: Key('series-watched'),
                            avatar: Icon(Icons.check_circle, size: 18),
                            label: Text('Visto'),
                          ),
                        Text(
                          '${allEpisodes.where(isWatched).length} de '
                          '${allEpisodes.length} episodios vistos',
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 44,
                    child: CardRow(
                      itemCount: d.seasons.length,
                      horizontalPadding: 20,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final s = d.seasons[i];
                        return ChoiceChip(
                          label: Text('Temporada $s'),
                          selected: s == selected,
                          onSelected: (_) => setState(() => _season = s),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final e in episodes)
                    Padding(
                      // The card brings its own margin of 4.
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: EpisodeCard(
                        number: e.number,
                        title: e.title,
                        imageUrl: e.imageUrl,
                        duration: durationLabel(e.duration),
                        plot: e.plot,
                        status: statusOf(e),
                        progress: episodeProgress['episode:${e.id}'],
                        onToggleWatched: () => toggleWatched(e),
                        trailing: DownloadButton(
                          item: downloadItemOfEpisode(series, e),
                          compact: true,
                          dense: true,
                        ),
                        onTap: () => play(
                          context,
                          episodeTarget(
                            ref.read(catalogRepositoryProvider),
                            d,
                            e,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 32),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
