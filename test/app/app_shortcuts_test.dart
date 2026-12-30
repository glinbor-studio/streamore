import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/app_shortcuts.dart';
import 'package:streamora/app/escape_back.dart';
import 'package:streamora/features/updates/domain/app_version.dart';
import 'package:streamora/features/updates/presentation/update_providers.dart';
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

  testWidgets('the side menu opens the help', (tester) async {
    await pumpDemo(tester, _window);
    await tester.tap(find.byKey(const Key('help')));
    await tester.pumpAndSettle();
    expect(find.text('Streamore para Windows'), findsOneWidget);
    expect(find.text('Atajos de teclado'), findsOneWidget);
  }, variant: _windows);

  testWidgets('the help tells which Streamore is installed', (tester) async {
    for (final (channel, version, text) in const [
      (UpdateChannel.github, '0.14.0', 'v0.14.0 · Descargada de GitHub'),
      (UpdateChannel.store, '0.14.0', 'v0.14.0 · Microsoft Store'),
      (UpdateChannel.test, '', 'Versión de prueba'),
    ]) {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            buildInfoProvider.overrideWithValue(
              BuildInfo(
                version: AppVersion.tryParse(version),
                channel: channel,
              ),
            ),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => showWindowsHelp(context),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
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

  testWidgets('there are no shortcuts outside Windows', (tester) async {
    await pumpDemo(tester, _window);
    await _control(tester, LogicalKeyboardKey.digit3);
    await _question(tester);

    expect(_section(tester), 1);
    expect(find.text('Atajos de teclado'), findsNothing);
    expect(find.byKey(const Key('help')), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
