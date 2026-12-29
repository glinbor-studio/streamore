import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/focus_visibility.dart';

/// Draws a 3 px ring around [child] while it, or a descendant, has keyboard
/// focus.
///
/// The ring is skipped for pointer and touch focus, so tapping a card does not
/// leave an outline behind: [FocusVisibility] decides, and outside it the
/// platform highlight mode does. Wrap the tappable (`InkWell`) itself; the
/// ring does not take focus and does not change the layout.
class FocusRing extends StatefulWidget {
  /// Creates a ring that follows a rounded rectangle of [borderRadius].
  const new({
    required this.child,
    required this.borderRadius,
    this.color = AppColors.accent,
    super.key,
  });

  /// The focusable content.
  final Widget child;

  /// Corner radius of the ring, matching the child's shape.
  final double borderRadius;

  /// Ring color.
  final Color color;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  bool _focused = false;
  bool _traditional =
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    super.dispose();
  }

  void _onHighlightMode(FocusHighlightMode mode) {
    final traditional = mode == FocusHighlightMode.traditional;
    if (mounted && traditional != _traditional) {
      setState(() => _traditional = traditional);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ringVisible =
        FocusVisibilityScope.maybeOf(context)?.ringVisible ?? _traditional;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (value) => setState(() => _focused = value),
      child: DecoratedBox(
        key: const Key('focus-ring'),
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: _focused && ringVisible
              ? Border.all(color: widget.color, width: 3)
              : null,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Opens [onMenu] with the remote menu key while [child] has focus.
///
/// Long press does not exist on a television remote, so the menu
/// button is how folder and title options stay reachable there.
/// The wrapper never takes focus itself.
class MenuKeyFocus extends StatelessWidget {
  /// Creates the wrapper around [child].
  const new({required this.child, this.onMenu, super.key});

  /// The focusable content.
  final Widget child;

  /// Opens the options, like a long press; null disables the key.
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: (node, event) {
      if (onMenu == null || event is! KeyDownEvent) {
        return KeyEventResult.ignored;
      }
      if (event.logicalKey == LogicalKeyboardKey.contextMenu) {
        onMenu!();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },
    child: child,
  );
}
