import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/widgets/adaptive_sheet.dart';
import 'package:streamora/shared/widgets/selector_tile.dart';

/// One option of an action sheet.
class SheetAction {
  /// Creates an action.
  const new({
    required this.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.enabled = true,
    this.destructive = false,
  });

  /// Key of the tile, for tests.
  final Key key;

  /// Icon at the start of the tile.
  final IconData icon;

  /// Tile text.
  final String label;

  /// Runs after the sheet closes.
  final VoidCallback onTap;

  /// Whether this is the option in use (sorting): checked like Categorías.
  final bool selected;

  /// Whether the action is available; unavailable ones are dimmed.
  final bool enabled;

  /// Draws the tile in red, for actions that cannot be undone.
  final bool destructive;
}

/// Shows a themed sheet with [actions] as selector tiles, like Categorías:
/// a bottom sheet on phones and a centred dialog on Windows.
Future<void> showActionSheet(
  BuildContext context, {
  required String title,
  required List<SheetAction> actions,
}) => showAdaptiveSheet(
  context,
  builder: (sheetContext) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SelectorSheetHeader(title: title),
        Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            itemCount: actions.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final action = actions[i];
              return SelectorTile(
                autofocus:
                    action.enabled && actions.indexWhere((a) => a.enabled) == i,
                key: action.key,
                icon: action.icon,
                label: action.label,
                selected: action.selected,
                enabled: action.enabled,
                destructive: action.destructive,
                onTap: () {
                  Navigator.pop(sheetContext);
                  action.onTap();
                },
              );
            },
          ),
        ),
      ],
    ),
  ),
);
