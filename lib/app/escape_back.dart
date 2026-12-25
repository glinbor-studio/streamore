import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Makes the Escape key do what the phone's back button does.
///
/// It asks the app navigator to pop, so screens that intercept "back" (an open
/// "Mi lista" folder, for example) behave the same way for both. A text field
/// or the player that handles Escape itself still wins, because the key reaches
/// the deepest focused widget first. On the first screen nothing happens.
class EscapeGoesBack extends StatelessWidget {
  /// Wraps [child]; [navigatorKey] is the key of the app navigator.
  const new({required this.navigatorKey, required this.child, super.key});

  /// Key of the navigator that should go back.
  final GlobalKey<NavigatorState> navigatorKey;

  /// The app.
  final Widget child;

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
    },
    child: child,
  );
}
