import 'package:material_ui/material_ui.dart';

/// Lifts [child] slightly and lights it with an accent border and glow while
/// a mouse is over it.
///
/// Touch never hovers, so phones are unaffected.
class HoverLift extends StatefulWidget {
  /// Creates the wrapper. [borderRadius] should match the child's corners.
  const new({required this.child, required this.borderRadius, super.key});

  /// Content to lift.
  final Widget child;

  /// Corner radius of the shadow, matching the child.
  final double borderRadius;

  @override
  State<HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<HoverLift> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered ? 1.04 : 1,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        // Only a lift and a dark shadow: the white outline and the glow
        // belong to the keyboard focus, and the two looked alike.
        child: DecoratedBox(
          key: const Key('hover-glow'),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            boxShadow: _hovered
                ? const [
                    BoxShadow(
                      color: Color(0x99000000),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
