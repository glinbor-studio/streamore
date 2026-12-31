import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Keys that mean "navigating without a pointer": arrows, Tab and the
/// page keys. A television remote sends the arrows.
final _navigationKeys = <LogicalKeyboardKey>{
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowDown,
  LogicalKeyboardKey.arrowLeft,
  LogicalKeyboardKey.arrowRight,
  LogicalKeyboardKey.tab,
  LogicalKeyboardKey.pageUp,
  LogicalKeyboardKey.pageDown,
  LogicalKeyboardKey.home,
  LogicalKeyboardKey.end,
};

/// Whether the focus ring should be drawn, for descendants that paint
/// their own (cards, rail, selectors). Buttons and chips read it through
/// the theme instead.
class FocusVisibilityScope extends InheritedWidget {
  /// Creates a scope carrying [ringVisible] and [television].
  const new({
    required this.ringVisible,
    required super.child,
    this.television = false,
    super.key,
  });

  /// True while the last navigation input was keys or a remote.
  final bool ringVisible;

  /// Whether this device is a television, used only with a remote.
  final bool television;

  /// The nearest scope, or null outside [FocusVisibility] (tests).
  static FocusVisibilityScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FocusVisibilityScope>();

  @override
  bool updateShouldNotify(FocusVisibilityScope oldWidget) =>
      ringVisible != oldWidget.ringVisible ||
      television != oldWidget.television;
}

/// Tracks the input method so the focus ring only shows for keyboard and
/// remote navigation, like `:focus-visible` on the web.
///
/// Touch and mouse hide the ring, including the initial focus of a
/// screen; arrows and Tab bring it back. On a television there is no
/// pointer, so [televisionLoader] showing one turns the ring on from the
/// start. [builder] receives the current visibility so the app can pick
/// the matching theme.
class FocusVisibility extends StatefulWidget {
  /// Creates the tracker around [builder].
  const new({required this.builder, this.televisionLoader, super.key});

  /// Builds the app with the current ring visibility.
  final Widget Function(BuildContext context, bool ringVisible) builder;

  /// Reports whether this device is a television; null never does.
  final Future<bool> Function()? televisionLoader;

  @override
  State<FocusVisibility> createState() => _FocusVisibilityState();
}

class _FocusVisibilityState extends State<FocusVisibility> {
  bool _ringVisible = false;
  bool _pointerUsed = false;
  bool _television = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    final loader = widget.televisionLoader;
    if (loader != null) {
      unawaited(
        loader().then((television) {
          if (mounted && television) {
            setState(() {
              _television = true;
              if (!_pointerUsed) _ringVisible = true;
            });
          }
        }),
      );
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent &&
        _navigationKeys.contains(event.logicalKey) &&
        !_ringVisible) {
      setState(() => _ringVisible = true);
    }
    // Never consume: the focused widget still needs the key.
    return false;
  }

  void _onPointerDown(PointerDownEvent event) {
    _pointerUsed = true;
    if (_ringVisible) {
      setState(() => _ringVisible = false);
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _onPointerDown,
    child: FocusVisibilityScope(
      ringVisible: _ringVisible,
      television: _television,
      child: Builder(
        builder: (context) => widget.builder(context, _ringVisible),
      ),
    ),
  );
}
