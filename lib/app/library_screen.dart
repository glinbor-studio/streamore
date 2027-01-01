import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/downloads_screen.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/app/library_actions.dart';
import 'package:streamora/app/library_sort_order.dart';
import 'package:streamora/app/library_widgets.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/features/catalog/presentation/movie_detail_screen.dart';
import 'package:streamora/features/catalog/presentation/series_detail_screen.dart';
import 'package:streamora/features/downloads/domain/download_item.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/library/domain/library_sort.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/action_sheet.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/directional_text_field.dart';
import 'package:streamora/shared/widgets/layout.dart';
import 'package:streamora/shared/widgets/undo_snackbar.dart';

typedef _Cover = ({String title, String? imageUrl});

typedef _Entry = ({
  String id,
  String name,
  IconData icon,
  String subtitle,
  List<_Cover> covers,
  LibraryFolder? folder,
});

/// Local library: a list of folders and, inside each, its titles.
class LibraryScreen extends ConsumerStatefulWidget {
  /// Creates the library screen. With [onExplore] an empty folder offers a
  /// way to browse titles.
  const new({this.onExplore, super.key});

  /// Called with the kind of title to browse from an empty folder.
  final ValueChanged<LibraryKind>? onExplore;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  /// Folder being viewed, or null for the list of folders.
  String? _openId;

  /// Folder whose tile regains focus when its view closes.
  String? _restoreFolderId;

  void _closeFolder() => setState(() {
    _restoreFolderId = _openId;
    _openId = null;
  });

  /// Grid or list chosen in this screen, until the saved choice reloads.
  bool? _gridOverride;

  /// Shows the folders as a grid or a list and remembers the choice.
  Future<void> _setGrid({required bool grid}) async {
    setState(() => _gridOverride = grid);
    try {
      await ref.read(libraryViewRepositoryProvider).save(grid: grid);
    } on Object {
      // The view still changes; it just is not remembered.
      return;
    }
    ref.invalidate(libraryGridProvider);
  }

  LibraryActions get _actions => ref.read(libraryActionsProvider);

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createFolder(LibraryState state) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) =>
          _FolderNameDialog(existing: [for (final f in state.folders) f.name]),
    );
    if (name == null) return;
    final id = await _actions.createFolder(name);
    if (id == null) {
      _notice('No se pudo crear la carpeta.');
    } else if (mounted) {
      setState(() => _openId = id);
    }
  }

  Future<void> _renameFolder(LibraryFolder folder, LibraryState state) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _FolderNameDialog(
        title: 'Renombrar carpeta',
        confirmLabel: 'Guardar',
        initialName: folder.name,
        existing: [
          for (final f in state.folders)
            if (f.id != folder.id) f.name,
        ],
      ),
    );
    if (name == null) return;
    if (!await _actions.renameFolder(folder.id, name)) {
      _notice('No se pudo renombrar la carpeta.');
    }
  }

  Future<void> _deleteFolder(LibraryFolder folder, LibraryState state) async {
    final count = state.inFolder(folder.id).length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('¿Eliminar «${folder.name}»?'),
        content: Text(
          count == 0
              ? 'La carpeta está vacía.'
              : count == 1
              ? 'El título volverá a Películas o Series.'
              : 'Los $count títulos volverán a Películas o Series.',
        ),
        actions: [
          TextButton(
            clipBehavior: Clip.none,
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('library-delete-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.live,
              foregroundColor: AppColors.onFill,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (await _actions.deleteFolder(folder.id)) {
      if (mounted && _openId == folder.id) setState(() => _openId = null);
    } else {
      _notice('No se pudo eliminar la carpeta.');
    }
  }

  Future<void> _pickSort(LibraryFolder folder, LibrarySort current) =>
      showActionSheet(
        context,
        title: 'Ordenar «${folder.name}»',
        actions: [
          for (final sort in LibrarySort.values)
            SheetAction(
              key: Key('library-sort-${sort.key}'),
              icon: Icons.swap_vert,
              label: sort.label,
              selected: sort == current,
              onTap: () => unawaited(_setSort(folder.id, sort)),
            ),
        ],
      );

  Future<void> _setSort(String folderId, LibrarySort sort) async {
    if (!await _actions.setSort(folderId, sort)) {
      _notice('No se pudo guardar el orden.');
    }
  }

  Future<void> _openFolderMenu(
    LibraryFolder folder,
    LibraryState state, {
    required bool isFirstCustom,
    required bool isLastCustom,
  }) => showActionSheet(
    context,
    title: folder.name,
    actions: [
      SheetAction(
        key: const Key('library-folder-sort'),
        icon: Icons.swap_vert,
        label: 'Ordenar por…',
        onTap: () => unawaited(_pickSort(folder, state.sortOf(folder.id))),
      ),
      if (!folder.isDefault) ...[
        SheetAction(
          key: const Key('library-folder-rename'),
          icon: Icons.edit_outlined,
          label: 'Renombrar',
          onTap: () => unawaited(_renameFolder(folder, state)),
        ),
        SheetAction(
          key: const Key('library-folder-left'),
          icon: Icons.arrow_upward,
          label: 'Subir',
          enabled: !isFirstCustom,
          onTap: () => unawaited(_reorder(folder.id, -1)),
        ),
        SheetAction(
          key: const Key('library-folder-right'),
          icon: Icons.arrow_downward,
          label: 'Bajar',
          enabled: !isLastCustom,
          onTap: () => unawaited(_reorder(folder.id, 1)),
        ),
        SheetAction(
          key: const Key('library-folder-delete'),
          icon: Icons.delete_outline,
          label: 'Eliminar',
          destructive: true,
          onTap: () => unawaited(_deleteFolder(folder, state)),
        ),
      ],
    ],
  );

  Future<void> _reorder(String folderId, int delta) async {
    if (!await _actions.moveFolder(folderId, delta)) {
      _notice('No se pudo mover la carpeta.');
    }
  }

  Future<void> _remove(LibraryItem item) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (!await _actions.removeItem(item.key)) {
      _notice('No se pudo quitar el título.');
      return;
    }
    showUndoSnackBar(
      messenger,
      message: 'Quitado de Mi lista',
      onUndo: () async {
        await _actions.restoreItem(item);
      },
    );
  }

  Future<void> _moveItem(LibraryItem item, String folderId) async {
    if (!await _actions.moveItem(item.key, folderId)) {
      _notice('No se pudo mover el título.');
    }
  }

  Future<void> _openItemMenu(
    LibraryItem item,
    String title,
    LibraryState state,
  ) => showActionSheet(
    context,
    title: title,
    actions: [
      for (final folder in state.folders)
        if (folder.id != item.folderId &&
            (!folder.isDefault ||
                folder.id == LibraryFolder.defaultId(item.kind)))
          SheetAction(
            key: Key('library-move-${folder.id}'),
            icon: Icons.drive_file_move_outlined,
            label: 'Mover a «${folder.name}»',
            onTap: () => unawaited(_moveItem(item, folder.id)),
          ),
      SheetAction(
        key: const Key('library-item-remove'),
        icon: Icons.bookmark_remove_outlined,
        label: 'Quitar de Mi lista',
        destructive: true,
        onTap: () => unawaited(_remove(item)),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final movies = ref.watch(moviesProvider).value ?? const <Movie>[];
    final series = ref.watch(seriesListProvider).value ?? const <Series>[];
    final movieById = <int, Movie>{for (final m in movies) m.id: m};
    final seriesById = <int, Series>{for (final s in series) s.id: s};

    LibraryMeta? metaOf(LibraryItem item) {
      if (item.kind == LibraryKind.movie) {
        final movie = movieById[item.id];
        return movie == null ? null : libraryMeta(movie.title, movie.year);
      }
      final show = seriesById[item.id];
      return show == null ? null : libraryMeta(show.title, show.year);
    }

    _Cover? coverOf(LibraryItem item) {
      if (item.kind == LibraryKind.movie) {
        final movie = movieById[item.id];
        return movie == null
            ? null
            : (title: cleanTitle(movie.title), imageUrl: movie.posterUrl);
      }
      final show = seriesById[item.id];
      return show == null
          ? null
          : (title: cleanTitle(show.title), imageUrl: show.coverUrl);
    }

    final async = ref.watch(libraryStateProvider);
    final downloads =
        ref
            .watch(downloadsProvider)
            .maybeWhen(data: (i) => i, orElse: () => null) ??
        const <DownloadItem>[];
    final savedCovers = ref.watch(downloadCoversProvider).value ?? const {};
    final downloadCovers = <_Cover>[
      for (final item in downloads)
        if (savedCovers[item.key] != null)
          (title: item.title, imageUrl: savedCovers[item.key]),
    ];
    if (_openId == downloadsFolderId) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _closeFolder();
        },
        child: DownloadsScreen(onBack: _closeFolder),
      );
    }
    return PopScope(
      canPop: _openId == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeFolder();
      },
      child: async.when(
        loading: () => const _LoadingView(),
        error: (_, _) => EmptyView(
          icon: Icons.error_outline,
          message: 'No se pudo cargar Mi lista.',
          actionLabel: 'Reintentar',
          onAction: () => ref.invalidate(libraryStateProvider),
        ),
        data: (state) {
          final openId = _openId;
          if (openId != null && state.hasFolder(openId)) {
            final folder = state.folders.firstWhere((f) => f.id == openId);
            return _FolderView(
              folder: folder,
              state: state,
              metaOf: metaOf,
              coverOf: coverOf,
              onBack: _closeFolder,
              onPickSort: () =>
                  unawaited(_pickSort(folder, state.sortOf(folder.id))),
              onMenu: () => unawaited(
                _openFolderMenu(
                  folder,
                  state,
                  isFirstCustom: _isFirstCustom(state, folder),
                  isLastCustom: _isLastCustom(state, folder),
                ),
              ),
              onRemove: (item) => unawaited(_remove(item)),
              onItemMenu: (item, title) =>
                  unawaited(_openItemMenu(item, title, state)),
              onOpen: (item) => _openItem(item, movieById, seriesById),
              onExplore: widget.onExplore,
            );
          }
          final grid =
              _gridOverride ??
              ref.watch(libraryGridProvider).value ??
              MediaQuery.sizeOf(context).width >= desktopBreakpoint;
          return _FoldersView(
            state: state,
            downloadCount: downloads.length,
            downloadCovers: downloadCovers.take(4).toList(),
            coversOf: (folder) => [
              for (final item in sortLibraryItems(
                state.inFolder(folder.id),
                state.sortOf(folder.id),
                metaOf,
              ))
                ?coverOf(item),
            ].take(4).toList(),
            grid: grid,
            onToggleView: () => _setGrid(grid: !grid),
            onCreate: () => unawaited(_createFolder(state)),
            autofocusFolderId: _restoreFolderId,
            onOpen: (id) => setState(() => _openId = id),
            onMenu: (folder) => unawaited(
              _openFolderMenu(
                folder,
                state,
                isFirstCustom: _isFirstCustom(state, folder),
                isLastCustom: _isLastCustom(state, folder),
              ),
            ),
          );
        },
      ),
    );
  }

  bool _isFirstCustom(LibraryState state, LibraryFolder folder) {
    final custom = state.folders.where((f) => !f.isDefault);
    return custom.isNotEmpty && custom.first.id == folder.id;
  }

  bool _isLastCustom(LibraryState state, LibraryFolder folder) {
    final custom = state.folders.where((f) => !f.isDefault);
    return custom.isNotEmpty && custom.last.id == folder.id;
  }

  void _openItem(
    LibraryItem item,
    Map<int, Movie> movieById,
    Map<int, Series> seriesById,
  ) {
    final movie = item.kind == LibraryKind.movie ? movieById[item.id] : null;
    final show = item.kind == LibraryKind.series ? seriesById[item.id] : null;
    if (movie != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MovieDetailScreen(movie: movie),
        ),
      );
    } else if (show != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SeriesDetailScreen(series: show),
        ),
      );
    }
  }
}

String _count(int n) => switch (n) {
  0 => 'Vacía',
  1 => '1 título',
  _ => '$n títulos',
};

class _LoadingView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => Skeletonizer(
    child: ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
      children: [
        const TopPad(),
        const _Header(
          summary: '0 títulos · 0 carpetas',
          grid: false,
          onToggleView: null,
          onCreate: null,
        ),
        for (var i = 0; i < 5; i++)
          FolderRow(
            name: 'Carpeta de ejemplo',
            subtitle: '8 títulos',
            covers: const [],
            onTap: () {},
            onMenu: () {},
          ),
      ],
    ),
  );
}

class _Header extends StatelessWidget {
  const new({
    required this.summary,
    required this.grid,
    required this.onToggleView,
    required this.onCreate,
  });

  final String summary;
  final bool grid;
  final VoidCallback? onToggleView;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mi lista',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              Text(
                summary,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          key: const Key('library-view-toggle'),
          tooltip: grid ? 'Ver como lista' : 'Ver como cuadrícula',
          icon: Icon(grid ? Icons.view_list_outlined : Icons.grid_view),
          onPressed: onToggleView,
        ),
        IconButton(
          key: const Key('library-new-folder'),
          tooltip: 'Nueva carpeta',
          icon: const Icon(Icons.add),
          onPressed: onCreate,
        ),
        const SizedBox(width: 8),
      ],
    ),
  );
}

class _FoldersView extends StatelessWidget {
  const new({
    required this.state,
    required this.downloadCount,
    required this.downloadCovers,
    required this.coversOf,
    required this.grid,
    required this.onToggleView,
    required this.onCreate,
    required this.onOpen,
    required this.onMenu,
    this.autofocusFolderId,
  });

  final String? autofocusFolderId;
  final LibraryState state;
  final int downloadCount;
  final List<_Cover> downloadCovers;
  final List<_Cover> Function(LibraryFolder folder) coversOf;
  final bool grid;
  final VoidCallback onToggleView;
  final VoidCallback onCreate;
  final ValueChanged<String> onOpen;
  final ValueChanged<LibraryFolder> onMenu;

  /// The folders in display order, with the downloads after the built-in
  /// ones. `folder` is null for the downloads, which have no menu.
  List<_Entry> get _entries {
    final folders = state.folders;
    final entries = [
      for (final folder in folders)
        (
          id: folder.id,
          name: folder.name,
          icon: libraryFolderIcon(folder.id),
          subtitle: _count(state.inFolder(folder.id).length),
          covers: coversOf(folder),
          folder: folder as LibraryFolder?,
        ),
    ];
    final downloads = (
      id: downloadsFolderId,
      name: 'Descargas',
      icon: libraryFolderIcon(downloadsFolderId),
      subtitle: switch (downloadCount) {
        0 => 'Sin descargas',
        1 => '1 descarga',
        _ => '$downloadCount descargas',
      },
      covers: downloadCovers,
      folder: null as LibraryFolder?,
    );
    final at = folders.where((f) => f.isDefault).length;
    return [...entries.take(at), downloads, ...entries.skip(at)];
  }

  @override
  Widget build(BuildContext context) {
    final folders = state.folders;
    final entries = _entries;
    final customCount = folders.where((f) => !f.isDefault).length;
    final titles = state.items.length == 1
        ? '1 título'
        : '${state.items.length} títulos';
    final header = SliverPadding(
      // Same side space as the folders.
      padding: const EdgeInsets.symmetric(horizontal: 8),
      sliver: SliverToBoxAdapter(
        child: _Header(
          summary: customCount == 0
              ? titles
              : '$titles · ${folders.length} carpetas',
          grid: grid,
          onToggleView: onToggleView,
          onCreate: onCreate,
        ),
      ),
    );
    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: TopPad()),
        header,
        if (grid)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, shellBottomPadding),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                childAspectRatio: 0.74,
              ),
              itemCount: entries.length,
              itemBuilder: (context, i) {
                final e = entries[i];
                return FolderTile(
                  autofocus: e.id == autofocusFolderId,
                  key: Key('library-folder-${e.id}'),
                  name: e.name,
                  subtitle: e.subtitle,
                  covers: e.covers,
                  icon: e.icon,
                  iconKey: Key('library-folder-icon-${e.id}'),
                  menuKey: Key('library-folder-menu-${e.id}'),
                  onTap: () => onOpen(e.id),
                  onMenu: e.folder == null ? null : () => onMenu(e.folder!),
                );
              },
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, shellBottomPadding),
            sliver: SliverConstrainedCrossAxis(
              maxExtent: wideListMaxWidth,
              sliver: SliverList.builder(
                itemCount: entries.length,
                itemBuilder: (context, i) {
                  final e = entries[i];
                  return FolderRow(
                    autofocus: e.id == autofocusFolderId,
                    key: Key('library-folder-${e.id}'),
                    name: e.name,
                    subtitle: e.subtitle,
                    covers: e.covers,
                    icon: e.icon,
                    iconKey: Key('library-folder-icon-${e.id}'),
                    menuKey: Key('library-folder-menu-${e.id}'),
                    onTap: () => onOpen(e.id),
                    onMenu: e.folder == null ? null : () => onMenu(e.folder!),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _FolderView extends StatelessWidget {
  const new({
    required this.folder,
    required this.state,
    required this.metaOf,
    required this.coverOf,
    required this.onBack,
    required this.onPickSort,
    required this.onMenu,
    required this.onRemove,
    required this.onItemMenu,
    required this.onOpen,
    required this.onExplore,
  });

  final LibraryFolder folder;
  final LibraryState state;
  final LibraryMeta? Function(LibraryItem item) metaOf;
  final _Cover? Function(LibraryItem item) coverOf;
  final VoidCallback onBack;
  final VoidCallback onPickSort;
  final VoidCallback onMenu;
  final ValueChanged<LibraryItem> onRemove;
  final void Function(LibraryItem item, String title) onItemMenu;
  final ValueChanged<LibraryItem> onOpen;
  final ValueChanged<LibraryKind>? onExplore;

  @override
  Widget build(BuildContext context) {
    final sort = state.sortOf(folder.id);
    final all = state.inFolder(folder.id);
    final items = sortLibraryItems(all, sort, metaOf);
    final theme = Theme.of(context);
    final isMovies = folder.id == LibraryFolder.movies;
    final isSeries = folder.id == LibraryFolder.series;

    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: TopPad()),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Row(
              children: [
                IconButton(
                  key: const Key('library-back'),
                  tooltip: 'Volver a Mi lista',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: onBack,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        folder.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${_count(all.length)} · ${sort.shortLabel}',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('library-sort'),
                  tooltip: 'Ordenar',
                  icon: const Icon(Icons.swap_vert),
                  onPressed: onPickSort,
                ),
                IconButton(
                  key: const Key('library-folder-menu'),
                  tooltip: 'Opciones de la carpeta',
                  icon: const Icon(Icons.more_vert),
                  onPressed: onMenu,
                ),
              ],
            ),
          ),
        ),
        if (items.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyView(
              icon: Icons.bookmark_border,
              message:
                  'Aún no hay nada guardado aquí. Usa «Mi lista» en un título.',
              actionLabel: isSeries ? 'Explorar series' : 'Explorar películas',
              onAction: onExplore == null
                  ? null
                  : () => onExplore!(
                      isSeries ? LibraryKind.series : LibraryKind.movie,
                    ),
              // A custom folder can hold both kinds, so it offers both.
              actions: [
                if (onExplore != null && !isMovies && !isSeries)
                  OutlinedButton(
                    clipBehavior: Clip.none,
                    onPressed: () => onExplore!(LibraryKind.series),
                    child: const Text('Explorar series'),
                  ),
              ],
            ),
          )
        else
          PosterGrid(
            top: 8,
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final meta = metaOf(item);
              if (meta == null) return const SizedBox.shrink();
              final type = item.kind == LibraryKind.movie
                  ? 'Película'
                  : 'Serie';
              final year = libraryYear(meta);
              return PosterCard(
                autofocus: index == 0,
                onLongPress: () => onItemMenu(item, meta.title),
                title: meta.title,
                imageUrl: coverOf(item)?.imageUrl,
                subtitle: sort.isByYear ? '${year ?? 'Sin año'} · $type' : type,
                onTap: () => onOpen(item),
                onRemove: () => onRemove(item),
                removeKey: Key('library-remove-${item.key}'),
                removeTooltip: 'Quitar de Mi lista',
              );
            },
          ),
      ],
    );
  }
}

class _FolderNameDialog extends StatefulWidget {
  const new({
    required this.existing,
    this.title = 'Nueva carpeta',
    this.confirmLabel = 'Crear',
    this.initialName = '',
  });

  final String title;
  final String confirmLabel;
  final String initialName;

  /// Names already in use, which cannot be repeated.
  final List<String> existing;

  @override
  State<_FolderNameDialog> createState() => _FolderNameDialogState();
}

class _FolderNameDialogState extends State<_FolderNameDialog> {
  late final _controller = TextEditingController(text: widget.initialName);
  late final FocusNode _focusNode = directionalTextFocusNode(_controller);

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  String? get _error =>
      folderNameError(_controller.text, existing: widget.existing);

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final untouched = _controller.text.trim().isEmpty;
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const Key('library-folder-name'),
        controller: _controller,
        focusNode: _focusNode,
        autofocus: true,
        maxLength: 40,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          counterText: '',
          errorMaxLines: 2,
          hintText: 'Nombre de la carpeta',
          errorText: untouched ? null : error,
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) {
          if (error == null) Navigator.of(context).pop(_controller.text.trim());
        },
      ),
      actions: [
        TextButton(
          clipBehavior: Clip.none,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('library-folder-save'),
          onPressed: error == null
              ? () => Navigator.of(context).pop(_controller.text.trim())
              : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
