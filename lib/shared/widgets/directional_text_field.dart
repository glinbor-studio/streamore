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
        return node.focusInDirection(direction)
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      },
    );
