import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/artwork.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';
import 'package:streamora/shared/widgets/hover_lift.dart';

/// 2:3 poster card used for movies and series.
class PosterCard extends StatelessWidget {
  /// Creates a poster card.
  const new({
    required this.title,
    required this.onTap,
    this.imageUrl,
    this.subtitle,
    this.width = 140,
    this.progress,
    this.onRemove,
    this.removeKey = const Key('continue-remove'),
    this.removeTooltip = 'Quitar de Seguir viendo',
    this.badge,
    super.key,
  });

  /// Short tag drawn on the poster corner (a quality such as "4K").
  final String? badge;

  /// Item title.
  final String title;

  /// Poster URL, if any.
  final String? imageUrl;

  /// Small line under the poster (year, rating...).
  final String? subtitle;

  /// Card width; height follows the 2:3 ratio.
  final double width;

  /// Watched fraction (0 to 1) shown as a bar, or null for none.
  final double? progress;

  /// Called when the card is tapped.
  final VoidCallback onTap;

  /// Optional remove action shown as an X on the poster.
  final VoidCallback? onRemove;

  /// Key of the remove button.
  final Key removeKey;

  /// Tooltip of the remove button.
  final String removeTooltip;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: HoverLift(
        borderRadius: 10,
        child: FocusRing(
          borderRadius: 10,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 2 / 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Artwork(title: title, imageUrl: imageUrl),
                        if (badge != null)
                          Positioned(
                            top: 6,
                            left: 6,
                            child: _Badge(label: badge!),
                          ),
                        if (progress != null)
                          // Says that a tap resumes playback right away.
                          // Centered and translucent: the whole card is
                          // tappable, so the mark must not look like the
                          // only place to tap.
                          const Center(
                            key: Key('resume-mark'),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Color(0x73000000),
                                shape: BoxShape.circle,
                                border: Border.fromBorderSide(
                                  BorderSide(color: Colors.white70, width: 1.5),
                                ),
                              ),
                              child: Padding(
                                padding: EdgeInsets.all(10),
                                child: Icon(
                                  Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 36,
                                ),
                              ),
                            ),
                          ),
                        if (progress != null)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: LinearProgressIndicator(
                              // Even a few seconds of progress stays visible.
                              value: progress!.clamp(0.04, 1.0),
                              minHeight: 6,
                              backgroundColor: Colors.black54,
                            ),
                          ),
                        if (onRemove != null)
                          Positioned(
                            top: 0,
                            right: 0,
                            child: _RemoveButton(
                              onRemove: onRemove!,
                              buttonKey: removeKey,
                              tooltip: removeTooltip,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // Keeps the text off the focus ring drawn on the card edge.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small tag drawn on a poster corner.
class _Badge extends StatelessWidget {
  const new({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: Colors.white24),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    ),
  );
}

/// Small X button that removes a card from its list.
///
/// The circle is 28 px but the touch target is 48 px.
class _RemoveButton extends StatelessWidget {
  /// Creates the button.
  const new({
    required this.onRemove,
    required this.buttonKey,
    required this.tooltip,
  });

  /// Called when the button is tapped.
  final VoidCallback onRemove;

  /// Key of the touch target.
  final Key buttonKey;

  /// Tooltip text.
  final String tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkResponse(
      key: buttonKey,
      onTap: onRemove,
      radius: 24,
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.72),
              shape: BoxShape.circle,
            ),
            child: const SizedBox.square(
              dimension: 28,
              child: Icon(Icons.close, size: 16, color: AppColors.text),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Visual state of an episode in a series list.
enum EpisodeStatus {
  /// Not played yet: still and synopsis stay hidden.
  unwatched,

  /// Started but not finished: still visible with saved progress.
  watching,

  /// Finished or manually marked as watched.
  watched,
}

/// Episode card whose thumbnail fills the whole card height.
class EpisodeCard extends StatefulWidget {
  /// Creates an episode card.
  const new({
    required this.number,
    required this.title,
    required this.onTap,
    this.imageUrl,
    this.duration,
    this.plot,
    this.status = EpisodeStatus.unwatched,
    this.progress,
    this.onToggleWatched,
    this.trailing,
    super.key,
  });

  /// Episode number.
  final int number;

  /// Episode title.
  final String title;

  /// Still image URL, if any.
  final String? imageUrl;

  /// Human readable duration.
  final String? duration;

  /// Short synopsis.
  final String? plot;

  /// Whether the episode is unwatched, in progress or watched.
  final EpisodeStatus status;

  /// Watched fraction shown while [status] is `watching`.
  final double? progress;

  /// Called when the watched marker is toggled.
  final VoidCallback? onToggleWatched;

  /// Extra action over the corner of the thumbnail, such as a download button.
  ///
  /// It should bring its own backdrop and a 48 dp touch target.
  final Widget? trailing;

  /// Called when tapped.
  final VoidCallback onTap;

  @override
  State<EpisodeCard> createState() => _EpisodeCardState();
}

class _EpisodeCardState extends State<EpisodeCard> {
  bool _revealed = false;

  bool get _hideSpoilers => widget.status == EpisodeStatus.unwatched;

  @override
  Widget build(BuildContext context) {
    final EpisodeCard(
      :number,
      :title,
      :imageUrl,
      :duration,
      :plot,
      :status,
      :progress,
      :onToggleWatched,
      :trailing,
      :onTap,
    ) = widget;
    final showSynopsisBelow = _revealed && plot != null;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: FocusRing(
        borderRadius: 16,
        child: InkWell(
          key: const Key('episode-card-body'),
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 160,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_hideSpoilers)
                          ImageFiltered(
                            imageFilter: ui.ImageFilter.blur(
                              sigmaX: 8,
                              sigmaY: 8,
                            ),
                            child: ExcludeSemantics(
                              child: Artwork(
                                title: title,
                                imageUrl: imageUrl,
                                showTitle: false,
                              ),
                            ),
                          )
                        else
                          Artwork(
                            title: title,
                            imageUrl: imageUrl,
                            showTitle: false,
                          ),
                        Positioned(
                          top: 6,
                          left: 6,
                          child: _StatusChip(status: status),
                        ),
                        if (trailing != null)
                          Positioned(top: 0, right: 0, child: trailing),
                        if (status == EpisodeStatus.watching &&
                            progress != null)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 4,
                              backgroundColor: Colors.black54,
                            ),
                          ),
                        Center(
                          child: Icon(
                            Icons.play_circle_outline,
                            color: AppColors.text.withValues(alpha: 0.75),
                            size: 36,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      const SizedBox(width: 160),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$number. $title',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (duration != null)
                                Text(
                                  duration,
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              if (plot != null && !showSynopsisBelow) ...[
                                const SizedBox(height: 4),
                                Text(
                                  _hideSpoilers
                                      ? 'Sinopsis oculta para evitar spoilers'
                                      : plot,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              if (onToggleWatched != null || plot != null)
                                Row(
                                  children: [
                                    if (plot != null)
                                      Expanded(
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: TextButton(
                                            key: Key('episode-reveal-$number'),
                                            onPressed: () => setState(
                                              () => _revealed = !_revealed,
                                            ),
                                            style: TextButton.styleFrom(
                                              foregroundColor:
                                                  AppColors.textMuted,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 4,
                                                  ),
                                              textStyle: Theme.of(context)
                                                  .textTheme
                                                  .labelMedium,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    _revealed
                                                        ? 'Ocultar sinopsis'
                                                        : 'Mostrar sinopsis',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                Icon(
                                                  _revealed
                                                      ? Icons.expand_less
                                                      : Icons.expand_more,
                                                  size: 18,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (plot == null) const Spacer(),
                                    if (onToggleWatched != null)
                                      IconButton(
                                        key: Key('episode-watched-$number'),
                                        tooltip: status == EpisodeStatus.watched
                                            ? 'Marcar como no visto'
                                            : 'Marcar como visto',
                                        onPressed: onToggleWatched,
                                        icon: Icon(
                                          status == EpisodeStatus.watched
                                              ? Icons.check_circle
                                              : Icons.check_circle_outline,
                                          color: status == EpisodeStatus.watched
                                              ? AppColors.accent
                                              : AppColors.textMuted,
                                        ),
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (showSynopsisBelow)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      plot,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const new({required this.status});

  final EpisodeStatus status;

  @override
  Widget build(BuildContext context) {
    // Most episodes are unwatched, so only the other states get a badge.
    if (status == EpisodeStatus.unwatched) return const SizedBox.shrink();
    final (icon, label) = switch (status) {
      EpisodeStatus.unwatched => (Icons.visibility_off, 'No visto'),
      EpisodeStatus.watching => (Icons.play_arrow, 'En progreso'),
      EpisodeStatus.watched => (Icons.check, 'Visto'),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: AppColors.accent),
            const SizedBox(width: 3),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Square-ish live channel tile.
///
/// Logos are shown whole on a neutral surface so dark or transparent logos
/// stay readable; channels without a logo get the generated artwork.
class ChannelCard extends StatelessWidget {
  /// Creates a channel card.
  const new({
    required this.title,
    required this.onTap,
    this.logoUrl,
    this.badge,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.favoriteKey,
    this.onRemove,
    this.removeKey,
    this.onLongPress,
    super.key,
  });

  /// Called on a long press (or right click), e.g. to pick a quality.
  final VoidCallback? onLongPress;

  /// Channel name.
  final String title;

  /// Logo URL, if any.
  final String? logoUrl;

  /// Short label on the logo, such as a quality ("HD").
  final String? badge;

  /// Whether the channel is starred.
  final bool isFavorite;

  /// Stars or unstars the channel; no star button when null.
  final VoidCallback? onToggleFavorite;

  /// Key of the star button, for tests.
  final Key? favoriteKey;

  /// Removes the channel from its list; no X button when null.
  final VoidCallback? onRemove;

  /// Key of the remove button, for tests.
  final Key? removeKey;

  /// Called when tapped.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final toggle = onToggleFavorite;
    final remove = onRemove;
    final card = _buildCard();
    if (toggle == null && badge == null && remove == null) return card;
    return Stack(
      children: [
        Positioned.fill(child: card),
        if (badge case final label?)
          Positioned(top: 8, left: 8, child: _Badge(label: label)),
        // Like everywhere else, the X owns the top-right corner. On a
        // removable card the star moves to the top-left, below the
        // quality badge when there is one.
        if (remove != null)
          Positioned(
            top: 0,
            right: 0,
            child: _RemoveButton(
              onRemove: remove,
              buttonKey: removeKey ?? const Key('channel-remove'),
              tooltip: 'Quitar de Vistos hace poco',
            ),
          ),
        if (toggle != null)
          Positioned(
            top: remove != null && badge != null ? 28 : 0,
            left: remove != null ? 0 : null,
            right: remove != null ? null : 0,
            child: IconButton(
              key: favoriteKey,
              tooltip: isFavorite
                  ? 'Quitar de favoritos'
                  : 'Añadir a favoritos',
              onPressed: toggle,
              icon: Icon(
                isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                color: isFavorite ? AppColors.favorite : AppColors.textMuted,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCard() {
    final logo = logoUrl;
    final hasLogo = logo != null && logo.isNotEmpty;
    return HoverLift(
      borderRadius: 16,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: FocusRing(
          borderRadius: 16,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            onSecondaryTap: onLongPress,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: hasLogo
                      ? ColoredBox(
                          key: const Key('channel-logo-surface'),
                          color: AppColors.surfaceHigh,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Artwork(
                              title: title,
                              imageUrl: logo,
                              showTitle: false,
                              fit: BoxFit.contain,
                            ),
                          ),
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            Artwork(title: title, showTitle: false),
                            Center(
                              child: Icon(
                                Icons.live_tv,
                                color: AppColors.text.withValues(alpha: 0.7),
                                size: 32,
                              ),
                            ),
                          ],
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
