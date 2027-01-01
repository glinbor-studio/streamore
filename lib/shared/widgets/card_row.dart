import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';

/// Horizontally scrolling row of cards, with ‹ › arrows for the mouse.
///
/// A mouse cannot drag a row, so the arrows appear at the edges while it is
/// over the row and there is more to see on that side. Touch never hovers and
/// the arrows never take focus, so phones and remotes are unaffected.
class CardRow extends StatefulWidget {
  /// Creates a row of [itemCount] items built lazily.
  const new({
    required this.itemCount,
    required this.itemBuilder,
    required this.separatorBuilder,
    this.scrollCacheExtent,
    this.horizontalPadding = 16,
    super.key,
  });

  /// Number of items.
  final int itemCount;

  /// Builds item `index`.
  final NullableIndexedWidgetBuilder itemBuilder;

  /// Builds the gap after item `index`.
  final IndexedWidgetBuilder separatorBuilder;

  /// How far outside the row items are kept ready; null for the default.
  final ScrollCacheExtent? scrollCacheExtent;

  /// Space before the first item and after the last one.
  final double horizontalPadding;

  @override
  State<CardRow> createState() => _CardRowState();
}

class _CardRowState extends State<CardRow> {
  final _controller = ScrollController();
  bool _hovered = false;
  bool _canGoBack = false;
  bool _canGoForward = false;

  /// Whether the keyboard or a remote is in use: the arrows step aside
  /// then, or they would cover the card with the focus at each edge.
  bool _keyboard = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _controller.dispose();
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent && !_keyboard && mounted) {
      setState(() => _keyboard = true);
    }
    return false;
  }

  bool _onMetrics(ScrollMetrics metrics) {
    // Half a pixel of slack for rounding at the ends.
    final back = metrics.extentBefore > 0.5;
    final forward = metrics.extentAfter > 0.5;
    if (back != _canGoBack || forward != _canGoForward) {
      setState(() {
        _canGoBack = back;
        _canGoForward = forward;
      });
    }
    return false;
  }

  void _move(int direction) {
    final position = _controller.position;
    final target =
        (position.pixels + direction * position.viewportDimension * 0.8).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        );
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpTo(target);
      return;
    }
    _controller.animateTo(
      target,
      duration: Durations.medium2,
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    // Moving the mouse brings the arrows back.
    onHover: (_) {
      if (_keyboard) setState(() => _keyboard = false);
    },
    onExit: (_) => setState(() => _hovered = false),
    child: Stack(
      fit: StackFit.expand,
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) => _onMetrics(n.metrics),
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (n) => _onMetrics(n.metrics),
            // The list would cut the focus glow above and below the cards.
            child: ClipRect(
              clipper: const _GlowClipper(),
              child: ListView.separated(
                controller: _controller,
                clipBehavior: Clip.none,
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(
                  horizontal: widget.horizontalPadding,
                ),
                itemCount: widget.itemCount,
                scrollCacheExtent: widget.scrollCacheExtent,
                separatorBuilder: widget.separatorBuilder,
                itemBuilder: widget.itemBuilder,
              ),
            ),
          ),
        ),
        if (_hovered && !_keyboard && _canGoBack)
          Align(
            alignment: Alignment.centerLeft,
            child: _RowArrow(
              key: const Key('row-back'),
              icon: Icons.chevron_left,
              tooltip: 'Anteriores',
              onPressed: () => _move(-1),
            ),
          ),
        if (_hovered && !_keyboard && _canGoForward)
          Align(
            alignment: Alignment.centerRight,
            child: _RowArrow(
              key: const Key('row-forward'),
              icon: Icons.chevron_right,
              tooltip: 'Siguientes',
              onPressed: () => _move(1),
            ),
          ),
      ],
    ),
  );
}

/// Clips the sides of the row and leaves room above and below for the glow.
class _GlowClipper extends CustomClipper<Rect> {
  const new();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    0,
    -AppFocus.glowReach,
    size.width,
    size.height + AppFocus.glowReach,
  );

  @override
  bool shouldReclip(_GlowClipper oldClipper) => false;
}

class _RowArrow extends StatelessWidget {
  const new({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ExcludeFocus(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: LayoutBuilder(
        builder: (context, constraints) => SizedBox.square(
          dimension: math.min(48, constraints.maxHeight),
          child: IconButton.filled(
            padding: EdgeInsets.zero,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.surfaceHigh,
              foregroundColor: AppColors.text,
              side: const BorderSide(color: AppColors.outline, width: 1.5),
            ),
            tooltip: tooltip,
            icon: Icon(icon),
            onPressed: onPressed,
          ),
        ),
      ),
    ),
  );
}
