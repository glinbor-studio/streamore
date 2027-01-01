import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/focus_visibility.dart';

/// Draws the [AppFocus] ring and glow around [child] while it, or a
/// descendant, has keyboard focus.
///
/// Only the ring nearest the focus lights. A focused chip with its own
/// ring, or a button that draws its own focus, inside a ringed card
/// leaves the card's ring off, so the focus never shows twice.
///
/// The ring is skipped for pointer and touch focus, so tapping a card does not
/// leave an outline behind: [FocusVisibility] decides, and outside it the
/// platform highlight mode does. Wrap the tappable (`InkWell`) itself; the
/// ring does not take focus and does not change the layout. Keep it outside
/// anything that clips, such as a `Card`, or the glow is cut.
class FocusRing extends StatefulWidget {
  /// Creates a ring that follows a rounded rectangle of [borderRadius].
  const new({required this.child, required this.borderRadius, super.key});

  /// The focusable content.
  final Widget child;

  /// Corner radius of the ring, matching the child's shape.
  final double borderRadius;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  /// The nodes of every ring, to tell them apart from other wrappers.
  static final _rings = Expando<bool>('focus ring');

  final _node = FocusNode(
    debugLabel: 'FocusRing',
    canRequestFocus: false,
    skipTraversal: true,
  );
  bool _focused = false;
  bool _traditional =
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  void initState() {
    super.initState();
    _rings[_node] = true;
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance
      ..removeHighlightModeListener(_onHighlightMode)
      ..removeListener(_onPrimaryFocus);
    _node.dispose();
    super.dispose();
  }

  void _onFocusChange(bool hasFocus) {
    if (hasFocus) {
      FocusManager.instance.addListener(_onPrimaryFocus);
    } else {
      FocusManager.instance.removeListener(_onPrimaryFocus);
    }
    _onPrimaryFocus();
  }

  /// Whether the focus is ours: nothing focusable and no other ring sits
  /// between the focused node and this ring.
  void _onPrimaryFocus() {
    final primary = FocusManager.instance.primaryFocus;
    var ours = false;
    if (_node.hasFocus && primary != null) {
      for (final node in primary.ancestors) {
        if (node == _node) {
          ours = true;
          break;
        }
        if (node.canRequestFocus || _rings[node] == true) break;
      }
    }
    if (mounted && ours != _focused) setState(() => _focused = ours);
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
    final visible = _focused && ringVisible;
    return Focus(
      focusNode: _node,
      onFocusChange: _onFocusChange,
      child: DecoratedBox(
        key: const Key('focus-ring'),
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: visible
              ? Border.all(color: AppColors.text, width: AppFocus.ringWidth)
              : null,
        ),
        child: CustomPaint(
          foregroundPainter: visible
              ? FocusGlowPainter(borderRadius: widget.borderRadius, gap: true)
              : null,
          child: widget.child,
        ),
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
