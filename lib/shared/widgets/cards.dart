import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/artwork.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';
import 'package:streamora/shared/widgets/focus_visibility.dart';
import 'package:streamora/shared/widgets/hover_lift.dart';

/// 2:3 poster card used for movies and series.
class PosterCard extends StatelessWidget {
  /// Creates a poster card.
  const new({
    required this.title,
    required this.onTap,
    this.badge,
    this.imageUrl,
    this.subtitle,
    this.width = 140,
    this.progress,
    this.onRemove,
    this.removeKey = const Key('continue-remove'),
    this.removeTooltip = 'Quitar de Seguir viendo',
    this.onLongPress,
    this.autofocus = false,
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

  /// Called on a long press, right click or the remote menu key.
  final VoidCallback? onLongPress;

  /// Whether the card takes the remote focus when it appears.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final television =
        FocusVisibilityScope.maybeOf(context)?.television ?? false;
    return SizedBox(
      width: width,
      child: HoverLift(
        borderRadius: AppRadii.small,
        child: FocusRing(
          borderRadius: AppRadii.small,
          child: MenuKeyFocus(
            onMenu: onLongPress,
            child: InkWell(
              autofocus: autofocus,
              onTap: onTap,
              onLongPress: onLongPress,
              onSecondaryTap: onLongPress,
              borderRadius: BorderRadius.circular(AppRadii.small),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: 2 / 3,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.small),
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
                  // Only a television always shows it: elsewhere the title
                  // needs the room.
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: television ? 8 : 4,
                    ),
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
      borderRadius: BorderRadius.circular(AppRadii.small),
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
    // The default highlight is a faint disc on a dark card.
    child: FocusRing(
      borderRadius: 24,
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

  /// Holds the whole card, to catch the focus coming in from outside.
  final FocusNode _cardNode = FocusNode(
    debugLabel: 'episode card',
    canRequestFocus: false,
    skipTraversal: true,
  );

  @override
  void dispose() {
    _cardNode.dispose();
    super.dispose();
  }

  /// With the keyboard or the remote, coming from outside the card (the
  /// seasons, for example) lands on the card, not on the download button
  /// over its picture, which plain traversal reached first.
  void _enterCard(bool focused) {
    if (!focused ||
        FocusManager.instance.highlightMode != FocusHighlightMode.traditional) {
      return;
    }
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null || _isEpisodeBody(primary)) return;
    _cardNode.traversalDescendants
        .where(_isEpisodeBody)
        .firstOrNull
        ?.requestFocus();
  }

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
    // Down and up go straight to the next or previous episode; the
    // buttons inside the card stay one press to the right.
    return Focus(
      focusNode: _cardNode,
      onFocusChange: _enterCard,
      onKeyEvent: _stepToEpisode,
      child: _FocusableCard(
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
                                            clipBehavior: Clip.none,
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
                                              // An empty circle: a grey tick
                                              // read as already seen.
                                              : Icons.radio_button_unchecked,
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
        borderRadius: BorderRadius.circular(AppRadii.medium),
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
    this.isFavorite = false,
    this.onToggleFavorite,
    this.favoriteKey,
    this.onRemove,
    this.removeKey,
    this.onLongPress,
    this.qualityLabel,
    this.onQualityTap,
    this.qualityKey,
    this.programmeLabel,
    this.programmeProgress,
    super.key,
  });

  /// Called on a long press (or right click), e.g. to pick a quality.
  final VoidCallback? onLongPress;

  /// Best quality shown on the compact bottom-right chip, e.g.
  /// "Full HD". With [onQualityTap] the chip is a selector (arrow);
  /// without it, it just states the only copy's quality.
  final String? qualityLabel;

  /// Opens the quality/copy picker; no chip when null.
  final VoidCallback? onQualityTap;

  /// Key of the quality chip, for tests.
  final Key? qualityKey;

  /// Channel name.
  final String title;

  /// Logo URL, if any.
  final String? logoUrl;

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

  /// Current programme line under the title, like
  /// «20:00–21:00 · Telediario». The area is reserved even when null,
  /// so the card never jumps when the guide arrives.
  final String? programmeLabel;

  /// Elapsed fraction of the current programme (0 to 1), shown as a
  /// thin bar under [programmeLabel].
  final double? programmeProgress;

  /// Called when tapped.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final toggle = onToggleFavorite;
    final remove = onRemove;
    final card = _buildCard();
    if (toggle == null && remove == null) {
      return card;
    }
    return Stack(
      children: [
        Positioned.fill(child: card),
        // The star always owns the top-left corner so it never
        // changes side between rows; the X owns the top-right corner
        // on removable cards. Quality lives only on the chip.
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
            top: 0,
            left: 0,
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
    final qualityTap = onQualityTap;
    return HoverLift(
      borderRadius: AppRadii.medium,
      child: _FocusableCard(
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          onSecondaryTap: onLongPress,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (hasLogo)
                      DecoratedBox(
                        key: const Key('channel-logo-surface'),
                        // A soft light behind the logo: dark logos
                        // vanished on the plain grey, white ones still
                        // stand out on it.
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            radius: 0.8,
                            colors: [_logoLight, AppColors.surfaceHigh],
                          ),
                        ),
                        child: Padding(
                          // Clear of the X above and the quality chip
                          // below, which covered it on small cards.
                          padding: EdgeInsets.fromLTRB(
                            onRemove == null ? 16 : 48,
                            onRemove == null ? 16 : 8,
                            onRemove == null ? 16 : 48,
                            qualityLabel == null ? 16 : 30,
                          ),
                          child: Artwork(
                            title: title,
                            imageUrl: logo,
                            showTitle: false,
                            fit: BoxFit.contain,
                          ),
                        ),
                      )
                    else ...[
                      Artwork(title: title, showTitle: false),
                      Padding(
                        // Above the quality chip, smaller if it must be.
                        padding: qualityLabel == null
                            ? EdgeInsets.zero
                            : const EdgeInsets.only(top: 4, bottom: 32),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Icon(
                            Icons.live_tv,
                            color: AppColors.text.withValues(alpha: 0.7),
                            size: 32,
                          ),
                        ),
                      ),
                    ],
                    // Inside the logo area, clear of the line above
                    // the title strip, even on small recent cards.
                    if (qualityLabel != null)
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: _QualityChip(
                          label: qualityLabel!,
                          chipKey: qualityKey ?? const Key('channel-quality'),
                          onTap: qualityTap,
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 3),
                    // Reserved whether or not the guide has this
                    // channel: same height, no layout jump.
                    SizedBox(
                      height: 15,
                      child: programmeLabel == null
                          ? null
                          : Text(
                              programmeLabel!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11.5,
                              ),
                            ),
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        key: const Key('channel-programme-progress'),
                        value: programmeProgress?.clamp(0.0, 1.0) ?? 0,
                        minHeight: 3,
                        backgroundColor: programmeLabel == null
                            ? Colors.transparent
                            : AppColors.text.withValues(alpha: 0.12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Whether [node] is the body of an episode card, not a button in it.
bool _isEpisodeBody(FocusNode node) =>
    node.context?.findAncestorWidgetOfExactType<InkWell>()?.key ==
    const Key('episode-card-body');

/// Moves the focus from an episode card, or a button in it, to the body
/// of the next (down) or previous (up) episode card, in one press, and
/// between the card and its buttons with right and left.
///
/// Plain traversal stopped first at the download button of each card,
/// so every episode took two presses. Without an episode that way the
/// key goes on, for example up to the seasons.
KeyEventResult _stepToEpisode(FocusNode card, KeyEvent event) {
  if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
    return KeyEventResult.ignored;
  }
  final key = event.logicalKey;
  // Right and left step between the card and the buttons inside it,
  // which sit over the picture, not to the right of the card.
  if (key == LogicalKeyboardKey.arrowRight ||
      key == LogicalKeyboardKey.arrowLeft) {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null) return KeyEventResult.ignored;
    final inside = [
      for (final node in card.traversalDescendants)
        if (node.canRequestFocus) node,
    ];
    final right = key == LogicalKeyboardKey.arrowRight;
    final target = right && _isEpisodeBody(primary)
        ? inside.where((node) => !_isEpisodeBody(node)).firstOrNull
        : !right && !_isEpisodeBody(primary)
        ? inside.where(_isEpisodeBody).firstOrNull
        : null;
    if (target == null) return KeyEventResult.ignored;
    target.requestFocus();
    return KeyEventResult.handled;
  }
  final down = key == LogicalKeyboardKey.arrowDown;
  if (!down && key != LogicalKeyboardKey.arrowUp) {
    return KeyEventResult.ignored;
  }
  final scope = card.nearestScope;
  if (scope == null) return KeyEventResult.ignored;
  final here = card.rect;
  final bodies = [
    for (final node in scope.traversalDescendants)
      if (_isEpisodeBody(node) && !card.descendants.contains(node)) node,
  ];
  FocusNode? best;
  for (final node in bodies) {
    final top = node.rect.top;
    if (down ? top < here.bottom - 1 : top > here.top - 1) continue;
    final current = best?.rect.top;
    if (current == null || (down ? top < current : top > current)) {
      best = node;
    }
  }
  final target = best;
  if (target == null || target.context == null) return KeyEventResult.ignored;
  target.requestFocus();
  Scrollable.ensureVisible(
    target.context!,
    alignmentPolicy: down
        ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
        : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
  );
  return KeyEventResult.handled;
}

/// Centre of the light behind a channel logo.
final Color _logoLight = Color.alphaBlend(
  AppColors.text.withValues(alpha: 0.2),
  AppColors.surfaceHigh,
);

/// [Card] with the focus ring around it, not inside, where the card would
/// cut the glow. Takes the same room as a plain card.
class _FocusableCard extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(4),
    child: FocusRing(
      borderRadius: AppRadii.medium,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    ),
  );
}

/// Compact quality selector in the bottom-right of the logo area.
///
/// Follows the app's selector aesthetic (the "Categorías" picker):
/// translucent light fill, soft border, semibold text and an
/// expand-more icon. Tappable only when there are copies to pick.
class _QualityChip extends StatelessWidget {
  const new({required this.label, required this.chipKey, this.onTap});

  final String label;
  final Key chipKey;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.small);
    final content = Padding(
      padding: EdgeInsets.fromLTRB(8, 3, onTap == null ? 8 : 4, 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (onTap != null)
            const Icon(Icons.expand_more, size: 14, color: AppColors.text),
        ],
      ),
    );
    final chip = Material(
      key: chipKey,
      color: AppColors.text.withValues(alpha: 0.07),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: AppColors.text.withValues(alpha: 0.12)),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(onTap: onTap, onLongPress: onTap, child: content),
    );
    if (onTap == null) return chip;
    return Tooltip(
      message: 'Elegir calidad',
      child: FocusRing(borderRadius: AppRadii.small, child: chip),
    );
  }
}
