import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/app_shortcuts.dart';

/// Makes the Escape key do what the phone's back button does, and on Windows
/// also Alt with the left arrow and Backspace.
///
/// It asks the app navigator to pop, so screens that intercept "back" (an open
/// "Mi lista" folder, for example) behave the same way for both. A text field
/// or the player that handles Escape itself still wins, because the key reaches
/// the deepest focused widget first. On the first screen nothing happens.
class EscapeGoesBack extends StatelessWidget {
  /// Wraps [child]; [navigatorKey] is the key of the app navigator.
  const new({
    required this.navigatorKey,
    required this.inPlayer,
    required this.child,
    super.key,
  });

  /// Key of the navigator that should go back.
  final GlobalKey<NavigatorState> navigatorKey;

  /// Whether the player is open: Alt with the left arrow and Backspace do
  /// not leave it.
  final bool Function() inPlayer;

  /// The app.
  final Widget child;

  /// Goes back unless a text field has the keyboard or the player is open.
  void _back() {
    if (!isTyping() && !inPlayer()) navigatorKey.currentState?.maybePop();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          navigatorKey.currentState?.maybePop(),
      // A television remote's back key, when it reaches Dart as a
      // key event instead of a system pop.
      const SingleActivator(LogicalKeyboardKey.goBack): () =>
          navigatorKey.currentState?.maybePop(),
      const SingleActivator(LogicalKeyboardKey.browserBack): () =>
          navigatorKey.currentState?.maybePop(),
      if (defaultTargetPlatform == TargetPlatform.windows) ...{
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): _back,
        // As in a browser; a text field keeps the key for deleting.
        const SingleActivator(LogicalKeyboardKey.backspace): _back,
      },
    },
    child: child,
  );
}
