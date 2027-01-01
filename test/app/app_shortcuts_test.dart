import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/escape_back.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/detail_parts.dart';
import 'package:streamora/shared/widgets/nav.dart';

import 'adaptive_shell_test.dart' show pumpDemo;

const _window = Size(1280, 800);
final TargetPlatformVariant _windows = TargetPlatformVariant.only(
  TargetPlatform.windows,
);

/// Types a question mark. The simulator has no key for it, so it goes on the
/// slash, as in a US keyboard.
Future<void> pressQuestion(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.slash, character: '?');
  await tester.sendKeyUpEvent(LogicalKeyboardKey.slash);
}

Future<void> _press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  LogicalKeyboardKey? holding,
}) async {
  if (holding != null) await tester.sendKeyDownEvent(holding);
  await tester.sendKeyDownEvent(key);
  await tester.sendKeyUpEvent(key);
  if (holding != null) await tester.sendKeyUpEvent(holding);
  await tester.pumpAndSettle();
}

Future<void> _control(WidgetTester tester, LogicalKeyboardKey key) =>
    _press(tester, key, holding: LogicalKeyboardKey.controlLeft);

Future<void> _question(WidgetTester tester) async {
  await pressQuestion(tester);
  await tester.pumpAndSettle();
}

int _section(WidgetTester tester) =>
    tester.widget<IconRail>(find.byType(IconRail)).selectedIndex;

bool _searching(WidgetTester tester, String hint) {
  final field = find.ancestor(
    of: find.text(hint),
    matching: find.byType(TextField),
  );
  return tester.widget<TextField>(field).focusNode!.hasPrimaryFocus;
}

/// Key of the menu entry with the focus, if the focus is on the menu.
String? _focusedNav() {
  String? found;
  FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
    final key = e.widget.key;
    if (key is ValueKey<String> && key.value.startsWith('nav-')) {
      found = key.value;
    }
    return found == null;
  });
  final own = FocusManager.instance.primaryFocus?.context?.widget.key;
  if (own is ValueKey<String> && own.value.startsWith('nav-')) {
    found = own.value;
  }
  return found;
}

void main() {
  testWidgets('Ctrl and a number open each section, one after another', (
    tester,
  ) async {
    await pumpDemo(tester, _window);
    for (final (key, index) in const [
      (LogicalKeyboardKey.digit1, 0),
      (LogicalKeyboardKey.digit3, 2),
      (LogicalKeyboardKey.digit4, 3),
      (LogicalKeyboardKey.digit2, 1),
    ]) {
      await _control(tester, key);
      expect(_section(tester), index);
    }
  }, variant: _windows);

  testWidgets('Ctrl and a number work from a detail page too', (tester) async {
    await pumpDemo(tester, _window);
    await tester.tap(find.byType(PosterCard).first);
    await tester.pumpAndSettle();
    expect(find.byType(DetailBackButton), findsOneWidget);

    await _control(tester, LogicalKeyboardKey.digit4);

    expect(find.byType(DetailBackButton), findsNothing);
    expect(_section(tester), 3);
  }, variant: _windows);

  testWidgets('Ctrl and a number leave an open dialog alone', (tester) async {
    await pumpDemo(tester, _window);
    await _question(tester);
    expect(find.byType(Dialog), findsOneWidget);
    final before = _section(tester);

    await _control(tester, LogicalKeyboardKey.digit4);

    expect(find.byType(Dialog), findsOneWidget);
    expect(_section(tester), before);
  }, variant: _windows);

  testWidgets('with the focus on the menu, Ctrl and a number move it too', (
    tester,
  ) async {
    await pumpDemo(tester, _window);
    // The app opens with the focus on the menu, on the section shown.
    expect(
      _focusedNav(),
      'nav-${const ['live', 'movies', 'series', 'library'][_section(tester)]}',
    );

    await _control(tester, LogicalKeyboardKey.digit3);

    expect(_section(tester), 2);
    expect(_focusedNav(), 'nav-series');
  }, variant: _windows);

  testWidgets('Ctrl+F goes to the search of the section on display', (
    tester,
  ) async {
    await pumpDemo(tester, _window);
    await _control(tester, LogicalKeyboardKey.keyF);
    expect(_searching(tester, 'Buscar películas'), isTrue);

    await _press(tester, LogicalKeyboardKey.escape);
    await _control(tester, LogicalKeyboardKey.digit3);
    await _control(tester, LogicalKeyboardKey.keyF);
    expect(_searching(tester, 'Buscar series'), isTrue);
  }, variant: _windows);

  testWidgets('Ctrl+F does nothing in Mi lista, which has no search', (
    tester,
  ) async {
    await pumpDemo(tester, _window);
    await _control(tester, LogicalKeyboardKey.digit4);
    await _control(tester, LogicalKeyboardKey.keyF);

    expect(_section(tester), 3);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(tester.takeException(), isNull);
  }, variant: _windows);

  testWidgets('shortcuts are ignored while typing', (tester) async {
    await pumpDemo(tester, _window);
    await _control(tester, LogicalKeyboardKey.keyF);

    await _control(tester, LogicalKeyboardKey.digit3);
    await _question(tester);

    expect(_section(tester), 1);
    expect(find.text('Atajos de teclado'), findsNothing);
    expect(_searching(tester, 'Buscar películas'), isTrue);
  }, variant: _windows);

  testWidgets('AltGr and a number is not a shortcut', (tester) async {
    await pumpDemo(tester, _window);
    // Windows reports AltGr as Control and Alt together.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await _press(
      tester,
      LogicalKeyboardKey.digit3,
      holding: LogicalKeyboardKey.altRight,
    );
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

    expect(_section(tester), 1);
  }, variant: _windows);

  testWidgets('? opens the help, and ? or Escape closes it', (tester) async {
    await pumpDemo(tester, _window);
    for (final close in [
      () => _question(tester),
      () => _press(tester, LogicalKeyboardKey.escape),
    ]) {
      await _question(tester);
      expect(find.text('Atajos de teclado'), findsOneWidget);
      expect(find.text('Buscar'), findsOneWidget);
      expect(find.text('Pausar o seguir'), findsOneWidget);
      await close();
      expect(find.text('Atajos de teclado'), findsNothing);
    }
  }, variant: _windows);

  testWidgets('the help fits in the smallest window', (tester) async {
    await pumpDemo(tester, const Size(960, 560));
    await _question(tester);
    expect(find.text('Atajos de teclado'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: _windows);

  testWidgets('Alt and the left arrow go back from a detail page', (
    tester,
  ) async {
    await pumpDemo(tester, _window);
    await tester.tap(find.byType(PosterCard).first);
    await tester.pumpAndSettle();
    expect(find.byType(DetailBackButton), findsOneWidget);

    await _press(
      tester,
      LogicalKeyboardKey.arrowLeft,
      holding: LogicalKeyboardKey.altLeft,
    );
    expect(find.byType(DetailBackButton), findsNothing);
  }, variant: _windows);

  testWidgets('Backspace goes back from a detail page', (tester) async {
    await pumpDemo(tester, _window);
    await tester.tap(find.byType(PosterCard).first);
    await tester.pumpAndSettle();
    expect(find.byType(DetailBackButton), findsOneWidget);

    await _press(tester, LogicalKeyboardKey.backspace);
    expect(find.byType(DetailBackButton), findsNothing);
  }, variant: _windows);

  testWidgets('Backspace in the search box deletes, it does not go back', (
    tester,
  ) async {
    await pumpDemo(tester, _window);
    await _control(tester, LogicalKeyboardKey.keyF);
    await tester.enterText(find.byType(TextField).first, 'ab');
    await tester.pumpAndSettle();

    // An empty box too: the key stays with the field.
    for (var i = 0; i < 3; i++) {
      await _press(tester, LogicalKeyboardKey.backspace);
    }
    expect(_searching(tester, 'Buscar películas'), isTrue);
  }, variant: _windows);

  testWidgets('Backspace does not leave the player', (tester) async {
    for (final (inPlayer, page) in [(true, 'Player'), (false, 'Home')]) {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          navigatorKey: navigator,
          builder: (_, child) => EscapeGoesBack(
            navigatorKey: navigator,
            inPlayer: () => inPlayer,
            child: child!,
          ),
          home: const Text('Home'),
        ),
      );
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Text('Player')),
      );
      await tester.pumpAndSettle();
      await _press(tester, LogicalKeyboardKey.backspace);
      expect(find.text(page), findsOneWidget);
    }
  }, variant: _windows);

  testWidgets('Alt and the left arrow do not leave the player', (tester) async {
    for (final (inPlayer, page) in [(true, 'Player'), (false, 'Home')]) {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          navigatorKey: navigator,
          builder: (_, child) => EscapeGoesBack(
            navigatorKey: navigator,
            inPlayer: () => inPlayer,
            child: child!,
          ),
          home: const Text('Home'),
        ),
      );
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Text('Player')),
      );
      await tester.pumpAndSettle();
      await _press(
        tester,
        LogicalKeyboardKey.arrowLeft,
        holding: LogicalKeyboardKey.altLeft,
      );
      expect(find.text(page), findsOneWidget);
    }
  }, variant: _windows);

  testWidgets('a click on Canales or Guía keeps the focus there', (
    tester,
  ) async {
    await pumpDemo(tester, _window);
    await _control(tester, LogicalKeyboardKey.digit1);
    // Keyboard focus on a channel card, which the guide replaces.
    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await _press(tester, LogicalKeyboardKey.arrowDown);
    }
    Key? focused() => FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<InkWell>()
        ?.key;
    expect(focused(), isNull, reason: 'on a card, not on the selector');

    for (final key in ['live-view-guide', 'live-view-channels']) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      expect(focused(), Key(key));
    }
  }, variant: _windows);

  testWidgets('there are no shortcuts outside Windows', (tester) async {
    await pumpDemo(tester, _window);
    await _control(tester, LogicalKeyboardKey.digit3);
    await _question(tester);

    expect(_section(tester), 1);
    expect(find.text('Atajos de teclado'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
