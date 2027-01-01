import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/shared/widgets/action_sheet.dart';
import 'package:streamora/shared/widgets/undo_snackbar.dart';

/// Opens the My list options of a catalog title, from its poster.
///
/// Right click, long press and the remote menu key lead here, so a title
/// can be saved, moved or removed without opening its page. It offers
/// the same folders as the page's "Mi lista" button: the built-in one of
/// its kind and the user's own. Every change can be undone.
Future<void> showPosterLibraryMenu(
  BuildContext context,
  WidgetRef ref, {
  required LibraryKind kind,
  required int id,
  required String title,
}) async {
  final repo = ref.read(libraryRepositoryProvider);
  final key = LibraryItem.keyFor(kind, id);
  final List<LibraryItem> items;
  final List<LibraryFolder> stored;
  try {
    items = await repo.all();
    stored = await repo.folders();
  } on Object {
    return;
  }
  if (!context.mounted) return;
  final current = items.where((i) => i.key == key).firstOrNull;
  final folders = <LibraryFolder>[
    LibraryFolder.defaultFor(kind),
    for (final folder in stored)
      if (!folder.isDefault) folder,
  ];
  final messenger = ScaffoldMessenger.maybeOf(context);

  Future<void> change(
    Future<void> Function() write,
    String message,
    Future<void> Function() undo,
  ) async {
    try {
      await write();
    } on Object {
      return;
    } finally {
      ref.invalidate(libraryStateProvider);
    }
    showUndoSnackBar(
      messenger,
      message: message,
      onUndo: () async {
        await undo();
        ref.invalidate(libraryStateProvider);
      },
    );
  }

  LibraryItem itemIn(String folderId) => LibraryItem(
    key: key,
    kind: kind,
    id: id,
    folderId: folderId,
    addedAtMs: DateTime.now().millisecondsSinceEpoch,
  );

  final saved = current;
  await showActionSheet(
    context,
    title: title,
    actions: saved == null
        ? [
            for (final folder in folders)
              SheetAction(
                key: Key('poster-menu-add-${folder.id}'),
                icon: Icons.bookmark_add_outlined,
                label: folders.length == 1
                    ? 'Añadir a Mi lista'
                    : 'Guardar en «${folder.name}»',
                onTap: () => unawaited(
                  change(
                    () => repo.add(itemIn(folder.id)),
                    'Añadido a Mi lista',
                    () => repo.remove(key),
                  ),
                ),
              ),
          ]
        : [
            for (final folder in folders)
              if (folder.id != saved.folderId)
                SheetAction(
                  key: Key('poster-menu-move-${folder.id}'),
                  icon: Icons.drive_file_move_outlined,
                  label: 'Mover a «${folder.name}»',
                  onTap: () => unawaited(
                    change(
                      () => repo.move(key, folder.id),
                      'Movido a «${folder.name}»',
                      () => repo.move(key, saved.folderId),
                    ),
                  ),
                ),
            SheetAction(
              key: const Key('poster-menu-remove'),
              icon: Icons.bookmark_remove_outlined,
              label: 'Quitar de Mi lista',
              destructive: true,
              onTap: () => unawaited(
                change(
                  () => repo.remove(key),
                  'Quitado de Mi lista',
                  () => repo.add(saved),
                ),
              ),
            ),
          ],
  );
}
