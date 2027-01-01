import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/download_button.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/episode_status.dart';
import 'package:streamora/app/library_toggle.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/header_image_url.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/media_labels.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/features/catalog/presentation/playback_targets.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/artwork.dart';
import 'package:streamora/shared/widgets/detail_parts.dart';
import 'package:streamora/shared/widgets/expandable_text.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// Detail page of a movie with synopsis and Play button. When the
/// catalog holds the film in several qualities, a picker switches between
/// those copies; play, My list and download act on the picked one.
class MovieDetailScreen extends ConsumerStatefulWidget {
  /// Creates the screen, starting on [movie].
  const new({required this.movie, super.key});

  /// The movie to show first.
  final Movie movie;

  @override
  ConsumerState<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends ConsumerState<MovieDetailScreen> {
  late Movie movie = widget.movie;

  @override
  Widget build(BuildContext context) {
    final copies =
        ref.watch(movieCopiesProvider).value?[widget.movie.id]?.copies ??
        [widget.movie];
    final detail = ref.watch(movieDetailProvider(movie)).value;
    final plot = detail?.plot ?? movie.plot;
    final genres = genreList(detail?.genre ?? movie.genre);
    final isWide = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    // Same wording as the "Seguir viendo" card of a film left halfway.
    final resume =
        ref
            .watch(episodeProgressProvider)
            .value
            ?.containsKey('movie:${movie.id}') ??
        false;
    final meta = [
      ?copiesYear([movie, ...copies]),
      ?ratingLabel(movie.rating),
      ?durationLabel(detail?.duration),
    ].join('  ·  ');

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(leading: const DetailBackButton()),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: detailBackdropHeight(context, isWide ? 420 : 300),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Artwork(
                  title: movie.title,
                  // Faces sit near the top; a centred crop cut heads off,
                  // above all when the poster stands in for the backdrop.
                  alignment: Alignment.topCenter,
                  imageUrl: headerImageUrl(
                    detail?.backdropUrl ?? movie.posterUrl,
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
                DetailTitle(cleanTitle(movie.title)),
                const SizedBox(height: 6),
                Text(meta, style: const TextStyle(color: AppColors.textMuted)),
                if (genres.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  GenreChips(genres: genres),
                ],
                if (copies.length > 1) ...[
                  const SizedBox(height: 14),
                  QualityPicker(
                    labels: qualityLabels([for (final c in copies) c.title]),
                    ids: [for (final c in copies) c.id],
                    selectedId: movie.id,
                    onSelected: (id) => setState(
                      () => movie = copies.firstWhere((c) => c.id == id),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      // A remote lands on Play, not on the back arrow.
                      autofocus: true,
                      onPressed: () => play(
                        context,
                        movieTarget(ref.read(catalogRepositoryProvider), movie),
                      ),
                      icon: const Icon(Icons.play_arrow),
                      label: Text(resume ? 'Reanudar' : 'Reproducir'),
                    ),
                    LibraryToggleButton(kind: LibraryKind.movie, id: movie.id),
                    // Icon only on phones, so the three actions share a row.
                    DownloadButton(
                      item: downloadItemOfMovie(movie),
                      compact: !isWide,
                      outlined: true,
                    ),
                  ],
                ),
                if (plot != null) ...[
                  const SizedBox(height: 20),
                  ReadableText(
                    child: ExpandableText(
                      plot,
                      style: const TextStyle(height: 1.4),
                    ),
                  ),
                ],
                if (detail?.cast != null) ...[
                  const SizedBox(height: 16),
                  ReadableText(
                    child: Text(
                      'Reparto: ${detail!.cast}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                ],
                if (detail?.director != null) ...[
                  const SizedBox(height: 4),
                  ReadableText(
                    child: Text(
                      'Director: ${detail!.director}',
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                ],
                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
