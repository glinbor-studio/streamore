import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';

/// Draws a 2 px ring around [child] while it, or a descendant, has keyboard
/// focus.
///
/// The ring is skipped for pointer and touch focus, so tapping a card does not
/// leave an outline behind. Wrap the tappable (`InkWell`) itself; the ring does
/// not take focus and does not change the layout.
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

  bool get _keyboard =>
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (value) => setState(() => _focused = value),
      child: DecoratedBox(
        key: const Key('focus-ring'),
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: _focused && _keyboard
              ? Border.all(color: widget.color, width: 2)
              : null,
        ),
        child: widget.child,
      ),
    );
  }
}
