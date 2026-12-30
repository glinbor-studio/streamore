import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/help.dart';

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
/// own keys.
class AppShortcuts extends StatelessWidget {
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

  KeyEventResult _onKey(BuildContext context, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    // AltGr arrives as Control and Alt together, and it types characters.
    if (keyboard.isControlPressed && !keyboard.isAltPressed) {
      if (event.logicalKey == LogicalKeyboardKey.keyF) {
        return onSearch() ? KeyEventResult.handled : KeyEventResult.ignored;
      }
      final section = _sectionKeys.indexOf(event.logicalKey);
      if (section < 0 || isTyping()) return KeyEventResult.ignored;
      onSection(section);
      return KeyEventResult.handled;
    }
    if (event.character != '?' || isTyping()) return KeyEventResult.ignored;
    unawaited(showHelp(context, television: false));
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.windows) return child;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, event) => _onKey(context, event),
      child: child,
    );
  }
}
