import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/help.dart';
import 'package:streamora/features/player/presentation/player_screen.dart';

/// Whether the keyboard focus is in a text field.
bool isTyping() =>
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<EditableTextState>() !=
    null;

const List<LogicalKeyboardKey> _sectionKeys = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
];

/// Keyboard shortcuts of the home screen on Windows.
///
/// They only work with [child] on top, so dialogs and the player keep their
/// own keys. Ctrl and a number also work from a page opened over the home
/// screen, such as a detail page: it closes and the section opens.
class AppShortcuts extends StatefulWidget {
  /// Creates the shortcuts.
  const new({
    required this.onSection,
    required this.onSearch,
    required this.child,
    super.key,
  });

  /// Opens the section with this index.
  final ValueChanged<int> onSection;

  /// Moves to the search of the section; false when it has none.
  final bool Function() onSearch;

  /// The home screen.
  final Widget child;

  @override
  State<AppShortcuts> createState() => _AppShortcutsState();
}

class _AppShortcutsState extends State<AppShortcuts> {
  final bool _windows = defaultTargetPlatform == TargetPlatform.windows;

  @override
  void initState() {
    super.initState();
    if (_windows) HardwareKeyboard.instance.addHandler(_onPageKey);
  }

  @override
  void dispose() {
    if (_windows) HardwareKeyboard.instance.removeHandler(_onPageKey);
    super.dispose();
  }

  /// The section a key event asks for with Ctrl, or -1.
  int _sectionOf(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    // AltGr arrives as Control and Alt together, and it types characters.
    if (event is! KeyDownEvent ||
        !keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        isTyping()) {
      return -1;
    }
    return _sectionKeys.indexOf(event.logicalKey);
  }

  /// Ctrl and a number on a page over the home screen: the focus is not
  /// under [AppShortcuts.child] then, so the keys never reach [_onKey].
  bool _onPageKey(KeyEvent event) {
    final section = _sectionOf(event);
    if (section < 0 || !mounted) return false;
    final home = ModalRoute.of(context);
    if (home == null || home.isCurrent) return false;
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus == null ||
        ModalRoute.of(focus) is! PageRoute ||
        focus.findAncestorWidgetOfExactType<PlayerScreen>() != null) {
      return false;
    }
    Navigator.of(context).popUntil((route) => route == home);
    widget.onSection(section);
    return true;
  }

  KeyEventResult _onKey(BuildContext context, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed &&
        !keyboard.isAltPressed &&
        event.logicalKey == LogicalKeyboardKey.keyF) {
      return widget.onSearch()
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    final section = _sectionOf(event);
    if (section >= 0) {
      widget.onSection(section);
      return KeyEventResult.handled;
    }
    if (keyboard.isControlPressed && !keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    if (event.character != '?' || isTyping()) return KeyEventResult.ignored;
    unawaited(showHelp(context, television: false));
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    if (!_windows) return widget.child;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, event) => _onKey(context, event),
      child: widget.child,
    );
  }
}
