import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Device id of the pretend mouse, far from any real one.
const _device = 0x5EED;

/// Shows media_kit's desktop controls when Tab walks them.
///
/// Those controls appear only while a mouse hovers the video, and
/// media_kit offers no way to show them from code. With only a keyboard,
/// Tab moved through buttons nobody could see. Each Tab sends a hover
/// from a pretend mouse at the centre, which shows them as a mouse would
/// and keeps them up; the pretend mouse is removed when the player
/// closes, so nothing stays hovered behind it. The key itself goes on
/// to move the focus.
class KeyboardRevealsControls extends StatefulWidget {
  /// Wraps the video and its controls.
  const new({required this.child, super.key});

  /// The video with media_kit's desktop controls.
  final Widget child;

  @override
  State<KeyboardRevealsControls> createState() =>
      _KeyboardRevealsControlsState();
}

class _KeyboardRevealsControlsState extends State<KeyboardRevealsControls> {
  Offset? _at;
  int? _viewId;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.tab) {
      _hover();
    }
    return KeyEventResult.ignored;
  }

  void _hover() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final at = box.localToGlobal(box.size.center(Offset.zero));
    final viewId = View.of(context).viewId;
    _at = at;
    _viewId = viewId;
    GestureBinding.instance.handlePointerEvent(
      PointerHoverEvent(
        kind: PointerDeviceKind.mouse,
        device: _device,
        position: at,
        viewId: viewId,
      ),
    );
  }

  @override
  void dispose() {
    final at = _at;
    final viewId = _viewId;
    if (at != null && viewId != null) {
      GestureBinding.instance.handlePointerEvent(
        PointerRemovedEvent(
          kind: PointerDeviceKind.mouse,
          device: _device,
          position: at,
          viewId: viewId,
        ),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: _onKey,
    child: widget.child,
  );
}
