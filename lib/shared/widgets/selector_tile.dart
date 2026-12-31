import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';

/// One selectable option, styled like the category tiles: a bordered card on
/// a raised surface, tinted, outlined and checked when [selected].
///
/// Every picker in the app (categories, sorting, channel quality, audio and
/// subtitle tracks, library menus) draws its options with this tile so they
/// all look the same.
class SelectorTile extends StatelessWidget {
  /// Creates the tile.
  const new({
    required this.label,
    required this.onTap,
    this.subtitle,
    this.icon,
    this.selected = false,
    this.enabled = true,
    this.destructive = false,
    this.subtitleMaxLines = 1,
    this.footer,
    this.trailing,
    this.autofocus = false,
    super.key,
  });

  /// Main text of the option.
  final String label;

  /// Secondary text under [label], when the option needs telling apart.
  final String? subtitle;

  /// Icon at the start of the tile, when the option has one.
  final IconData? icon;

  /// Whether this is the option in use: accent tint, accent border, check.
  final bool selected;

  /// Whether the option can be picked; unavailable ones are dimmed.
  final bool enabled;

  /// Draws the tile in red, for actions that cannot be undone.
  final bool destructive;

  /// Runs when the tile is tapped; ignored while [enabled] is false.
  final VoidCallback onTap;

  /// Lines the subtitle may take before it ellipsizes; the guide rows
  /// give their description more room than a picker option needs.
  final int subtitleMaxLines;

  /// Extra content under the subtitle, like the progress bar of the
  /// programme running now in the guide panel.
  final Widget? footer;

  /// Extra content at the end of the tile, before the check.
  final Widget? trailing;

  /// Whether the tile takes the remote focus when it appears.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final foreground = destructive ? AppColors.live : AppColors.text;
    final tile = Material(
      color: selected ? AppColors.selectedTint : AppColors.surfaceHigh,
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
        autofocus: autofocus,
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20, color: foreground),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: subtitleMaxLines,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    if (footer != null) ...[const SizedBox(height: 8), footer!],
                  ],
                ),
              ),
              ?trailing,
              if (selected)
                const Icon(Icons.check, size: 18, color: AppColors.fill),
            ],
          ),
        ),
      ),
    );
    final ringed = FocusRing(borderRadius: AppRadii.medium, child: tile);
    return enabled ? ringed : Opacity(opacity: 0.45, child: ringed);
  }
}

/// Title row of a selector sheet, with a close button like Categorías.
class SelectorSheetHeader extends StatelessWidget {
  /// Creates the header.
  const new({required this.title, super.key});

  /// Sheet title.
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        IconButton(
          tooltip: 'Cerrar',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );
}
