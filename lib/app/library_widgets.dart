import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/artwork.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';
import 'package:streamora/shared/widgets/hover_lift.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// Cover of a folder: one poster, or a 2×2 mosaic of up to four titles.
///
/// An empty folder shows a folder icon.
class FolderMosaic extends StatelessWidget {
  /// Creates a cover from [covers], in the folder order.
  const new({
    required this.covers,
    this.radius = AppRadii.small,
    this.placeholder = Icons.folder_outlined,
    super.key,
  });

  /// Title and poster of the first titles, in the folder's order.
  final List<({String title, String? imageUrl})> covers;

  /// Corner radius.
  final double radius;

  /// Icon shown while the folder has no covers.
  final IconData placeholder;

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (covers.isEmpty) {
      content = ColoredBox(
        color: AppColors.surfaceHigh,
        child: Center(
          child: Icon(placeholder, size: 28, color: AppColors.textMuted),
        ),
      );
    } else if (covers.length == 1) {
      content = _cover(covers.first);
    } else {
      content = Column(
        children: [
          for (var row = 0; row < 2; row++)
            Expanded(
              child: Row(
                children: [
                  for (var col = 0; col < 2; col++)
                    Expanded(
                      child: row * 2 + col < covers.length
                          ? _cover(covers[row * 2 + col])
                          : const ColoredBox(
                              key: Key('mosaic-empty-slot'),
                              color: AppColors.surfaceHigh,
                              child: SizedBox.expand(),
                            ),
                    ),
                ],
              ),
            ),
        ],
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(aspectRatio: 1, child: content),
    );
  }

  Widget _cover(({String title, String? imageUrl}) cover) => SizedBox.expand(
    child: Artwork(
      title: cover.title,
      imageUrl: cover.imageUrl,
      showTitle: false,
    ),
  );
}

/// One folder as a compact row: cover, name, counter and a menu button.
class FolderRow extends StatelessWidget {
  /// Creates a folder row.
  const new({
    required this.name,
    required this.subtitle,
    required this.covers,
    required this.onTap,
    this.onMenu,
    this.icon = Icons.folder_outlined,
    this.iconKey,
    this.menuKey,
    this.autofocus = false,
    super.key,
  });

  /// Folder name.
  final String name;

  /// Secondary line, such as «8 títulos».
  final String subtitle;

  /// First covers, in the folder order.
  final List<({String title, String? imageUrl})> covers;

  /// Opens the folder.
  final VoidCallback onTap;

  /// Opens the folder menu; null for folders that have none.
  final VoidCallback? onMenu;

  /// Icon beside the name that says what kind of folder this is.
  final IconData icon;

  /// Key of the icon, for tests.
  final Key? iconKey;

  /// Key of the menu button, for tests.
  final Key? menuKey;

  /// Whether the folder takes the remote focus when it appears.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Windows and the TV: bigger, to read from further away.
    final large = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    final coverSize = large ? 96.0 : 64.0;
    return FocusRing(
      borderRadius: AppRadii.medium,
      child: MenuKeyFocus(
        onMenu: onMenu,
        child: InkWell(
          autofocus: autofocus,
          onTap: onTap,
          onLongPress: onMenu,
          // Right click, as on the posters: a mouse has no long press.
          onSecondaryTap: onMenu,
          borderRadius: BorderRadius.circular(AppRadii.medium),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 8,
              vertical: large ? 8 : 6,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: coverSize,
                  height: coverSize,
                  child: FolderMosaic(covers: covers, placeholder: icon),
                ),
                SizedBox(width: large ? 20 : 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            icon,
                            key: iconKey,
                            size: large ? 22 : 18,
                            color: AppColors.accent,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  (large
                                          ? theme.textTheme.titleLarge
                                          : theme.textTheme.titleMedium)
                                      ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: large ? 4 : 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: large ? 15 : 13,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onMenu != null)
                  IconButton(
                    key: menuKey,
                    tooltip: 'Opciones de la carpeta',
                    icon: const Icon(Icons.more_vert),
                    onPressed: onMenu,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One folder as a square tile for wide windows.
class FolderTile extends StatelessWidget {
  /// Creates a folder tile.
  const new({
    required this.name,
    required this.subtitle,
    required this.covers,
    required this.onTap,
    this.onMenu,
    this.icon = Icons.folder_outlined,
    this.iconKey,
    this.menuKey,
    this.autofocus = false,
    super.key,
  });

  /// Folder name.
  final String name;

  /// Secondary line, such as «8 títulos».
  final String subtitle;

  /// First covers, in the folder order.
  final List<({String title, String? imageUrl})> covers;

  /// Opens the folder.
  final VoidCallback onTap;

  /// Opens the folder menu; null for folders that have none.
  final VoidCallback? onMenu;

  /// Icon beside the name that says what kind of folder this is.
  final IconData icon;

  /// Key of the icon, for tests.
  final Key? iconKey;

  /// Key of the menu button, for tests.
  final Key? menuKey;

  /// Whether the folder takes the remote focus when it appears.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return HoverLift(
      borderRadius: AppRadii.medium,
      child: FocusRing(
        borderRadius: AppRadii.medium,
        child: MenuKeyFocus(
          onMenu: onMenu,
          child: InkWell(
            autofocus: autofocus,
            onTap: onTap,
            onLongPress: onMenu,
            onSecondaryTap: onMenu,
            borderRadius: BorderRadius.circular(AppRadii.medium),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      FolderMosaic(covers: covers, placeholder: icon),
                      if (onMenu != null)
                        Positioned(
                          top: 0,
                          right: 0,
                          child: _OverlayMenuButton(
                            buttonKey: menuKey,
                            onTap: onMenu!,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        icon,
                        key: iconKey,
                        size: 18,
                        color: AppColors.accent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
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
          ),
        ),
      ),
    );
  }
}

/// Round button over a cover, drawn like the remove button of a poster.
class _OverlayMenuButton extends StatelessWidget {
  const new({required this.onTap, this.buttonKey});

  final VoidCallback onTap;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Opciones de la carpeta',
    child: InkResponse(
      key: buttonKey,
      onTap: onTap,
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
              child: Icon(Icons.more_vert, size: 16, color: AppColors.text),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Id of the downloads entry in Mi lista. It is not a real folder: it has no
/// menu and cannot be renamed, moved or deleted.
const downloadsFolderId = 'downloads';

/// Icon that says what a folder is: its kind for the built-in ones, a plain
/// folder for the rest.
IconData libraryFolderIcon(String folderId) => switch (folderId) {
  LibraryFolder.movies => Icons.movie_outlined,
  LibraryFolder.series => AppIcons.series,
  downloadsFolderId => Icons.download_outlined,
  _ => Icons.folder_outlined,
};
