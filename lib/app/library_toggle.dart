import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/undo_snackbar.dart';

/// Sentinel used by the menu action that removes the saved item.
const _removeValue = '__library_remove__';

/// Button that saves a movie or series in a chosen local library folder.
class LibraryToggleButton extends ConsumerWidget {
  /// Creates the button for an item of [kind] with [id].
  const new({required this.kind, required this.id, super.key});

  /// Type of the item.
  final LibraryKind kind;

  /// Identifier inside the current catalog.
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = LibraryItem.keyFor(kind, id);
    final state = ref.watch(libraryStateProvider).value;

    LibraryItem? current;
    if (state != null) {
      for (final item in state.items) {
        if (item.key == key) {
          current = item;
          break;
        }
      }
    }
    final saved = current != null;
    final repo = ref.read(libraryRepositoryProvider);
    final folders = <LibraryFolder>[
      LibraryFolder.defaultFor(kind),
      for (final folder in state?.folders ?? const <LibraryFolder>[])
        if (!folder.isDefault) folder,
    ];

    Future<void> apply(String value) async {
      if (value == _removeValue) {
        await repo.remove(key);
      } else if (saved) {
        await repo.move(key, value);
      } else {
        await repo.add(
          LibraryItem(
            key: key,
            kind: kind,
            id: id,
            folderId: value,
            addedAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
      }
      if (context.mounted) ref.invalidate(libraryStateProvider);
    }

    final messenger = ScaffoldMessenger.maybeOf(context);

    void notify(String message, Future<void> Function() undo) {
      showUndoSnackBar(
        messenger,
        message: message,
        onUndo: () async {
          await undo();
          ref.invalidate(libraryStateProvider);
        },
      );
    }

    LibraryItem newItem(String folderId) => LibraryItem(
      key: key,
      kind: kind,
      id: id,
      folderId: folderId,
      addedAtMs: DateTime.now().millisecondsSinceEpoch,
    );

    // With a single folder there is nothing to choose: save or remove right
    // away and let the user undo it.
    Future<void> toggleDirectly() async {
      final item = current;
      if (item != null) {
        await repo.remove(key);
        notify('Quitado de Mi lista', () => repo.add(item));
      } else {
        await repo.add(newItem(folders.first.id));
        notify('Añadido a Mi lista', () => repo.remove(key));
      }
      if (context.mounted) ref.invalidate(libraryStateProvider);
    }

    final label = Text(saved ? 'En Mi lista' : 'Mi lista');
    final icon = Icon(
      saved ? Icons.bookmark_added : Icons.bookmark_add_outlined,
    );
    if (state != null && folders.length == 1) {
      return OutlinedButton.icon(
        clipBehavior: Clip.none,
        key: Key('library-toggle-$kind-$id'),
        icon: icon,
        label: label,
        onPressed: () => unawaited(toggleDirectly()),
      );
    }

    return PopupMenuButton<String>(
      key: Key('library-toggle-$kind-$id'),
      onSelected: (value) => unawaited(apply(value)),
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          enabled: false,
          height: 32,
          child: Text(
            saved ? 'Mover a…' : 'Guardar en…',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        for (final folder in folders)
          PopupMenuItem<String>(
            key: Key('library-destination-${folder.id}'),
            value: folder.id,
            child: Row(
              children: [
                Icon(
                  saved && current?.folderId == folder.id
                      ? Icons.check
                      : Icons.folder_outlined,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(folder.name),
              ],
            ),
          ),
        if (saved) const PopupMenuDivider(),
        if (saved)
          const PopupMenuItem<String>(
            key: Key('library-destination-remove'),
            value: _removeValue,
            child: Text(
              'Quitar de Mi lista',
              style: TextStyle(color: AppColors.live),
            ),
          ),
      ],
      child: IgnorePointer(
        child: OutlinedButton.icon(
          clipBehavior: Clip.none,
          icon: icon,
          label: label,
          onPressed: () {},
        ),
      ),
    );
  }
}
