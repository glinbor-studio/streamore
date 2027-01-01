import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Focus node for a text field that a remote can leave.
///
/// Down and up always exit to the control below or above, and left
/// and right exit at the text edges, while arrows inside the text
/// keep moving the cursor as usual. Without this a television
/// remote gets trapped in the first field it enters, because the
/// on-screen keyboard owns the arrows.
FocusNode directionalTextFocusNode(TextEditingController controller) =>
    FocusNode(
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        final selection = controller.selection;
        final direction = switch (event.logicalKey) {
          LogicalKeyboardKey.arrowDown => TraversalDirection.down,
          LogicalKeyboardKey.arrowUp => TraversalDirection.up,
          LogicalKeyboardKey.arrowRight
              when selection.isCollapsed &&
                  selection.baseOffset >= controller.text.length =>
            TraversalDirection.right,
          LogicalKeyboardKey.arrowLeft
              when selection.isCollapsed && selection.baseOffset <= 0 =>
            TraversalDirection.left,
          _ => null,
        };
        if (direction == null) return KeyEventResult.ignored;
        if (direction == TraversalDirection.down) {
          final below = firstInRowBelow(node);
          if (below != null) {
            below.requestFocus();
            Scrollable.ensureVisible(
              below.context!,
              alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            );
            return KeyEventResult.handled;
          }
        }
        return node.focusInDirection(direction)
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      },
    );

/// The leftmost control of the nearest row below [from], like reading
/// the screen, or null when nothing is below.
///
/// A search box is as wide as the screen, so the default traversal
/// picks whatever is nearest its centre: the fourth result, or the
/// second tab.
FocusNode? firstInRowBelow(FocusNode from) => rowBelow(from).firstOrNull;

/// The controls of the nearest row below [from], left to right.
///
/// Controls count as one row when their tops are within
/// [rowTolerance]; a star or chip inside a card sits a little lower
/// than the card, so the card itself comes first.
List<FocusNode> rowBelow(FocusNode from, {double rowTolerance = 24}) {
  final scope = from.nearestScope;
  final fromBox = from.context?.findRenderObject();
  if (scope == null || fromBox is! RenderBox || !fromBox.hasSize) {
    return const [];
  }
  final fromBottom = fromBox.localToGlobal(Offset(0, fromBox.size.height)).dy;
  final below = <(FocusNode, Offset)>[];
  for (final node in scope.traversalDescendants) {
    if (node == from || node is FocusScopeNode) continue;
    final box = node.context?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) continue;
    final at = box.localToGlobal(Offset.zero);
    if (at.dy >= fromBottom - 1) below.add((node, at));
  }
  if (below.isEmpty) return const [];
  final top = below.map((e) => e.$2.dy).reduce((a, b) => a < b ? a : b);
  final row = below.where((e) => e.$2.dy <= top + rowTolerance).toList()
    ..sort((a, b) => a.$2.dx.compareTo(b.$2.dx));
  return [for (final e in row) e.$1];
}
