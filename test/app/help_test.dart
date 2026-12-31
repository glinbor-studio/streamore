import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/help.dart';
import 'package:streamora/features/updates/domain/app_version.dart';
import 'package:streamora/features/updates/presentation/update_providers.dart';

import 'adaptive_shell_test.dart' show pumpDemo;

const _tv = Size(960, 540);
final TargetPlatformVariant _windows = TargetPlatformVariant.only(
  TargetPlatform.windows,
);

Future<void> _pumpHelp(
  WidgetTester tester, {
  required bool television,
  BuildInfo info = const BuildInfo(version: null, channel: UpdateChannel.test),
}) async {
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [buildInfoProvider.overrideWithValue(info)],
      child: MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showHelp(context, television: television),
            child: const Text('Abrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the side menu of Windows opens the keyboard shortcuts', (
    tester,
  ) async {
    await pumpDemo(tester, const Size(1280, 800));
    await tester.tap(find.byKey(const Key('help')));
    await tester.pumpAndSettle();

    expect(find.text('Streamore para Windows'), findsOneWidget);
    expect(find.text('Atajos de teclado'), findsOneWidget);
    expect(find.text('Botones del mando'), findsNothing);
  }, variant: _windows);

  testWidgets('a remote opens the help of the TV and closes it', (
    tester,
  ) async {
    await pumpDemo(tester, _tv, television: true);
    final entry = find.byKey(const Key('help'));
    for (
      var i = 0;
      i < 12 &&
          !Focus.of(
            tester.element(
              find.descendant(of: entry, matching: find.text('Ayuda')),
            ),
          ).hasPrimaryFocus;
      i++
    ) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(find.text('Streamore TV'), findsOneWidget);
    expect(find.text('Canal anterior o siguiente'), findsOneWidget);
    expect(find.text('Atajos de teclado'), findsNothing);
    expect(tester.takeException(), isNull);

    // The close button has the focus: OK closes the help.
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(find.text('Streamore TV'), findsNothing);
  });

  for (final size in const [Size(360, 800), Size(800, 360)]) {
    testWidgets('the phone explains its gestures at $size', (tester) async {
      await pumpDemo(tester, size);
      if (size.width < size.height) {
        await tester.tap(find.byKey(const Key('profile-menu')));
        await tester.pumpAndSettle();
      }
      final entry = find.byKey(const Key('help'));
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();

      expect(find.text('Streamore para Android'), findsOneWidget);
      expect(find.text('Ventana flotante'), findsOneWidget);
      expect(find.text('Atajos de teclado'), findsNothing);
      expect(find.text('Botones del mando'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the arrows of the remote scroll a help that does not fit', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(960, 300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpHelp(tester, television: true);
    final last = find.text('Subir o bajar el volumen');
    expect(last.hitTestable(), findsNothing);

    for (var i = 0; i < 5; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    expect(last.hitTestable(), findsOneWidget);
  });

  testWidgets('the help tells which Streamore is installed', (tester) async {
    for (final (channel, version, text) in const [
      (UpdateChannel.github, '0.14.0', 'v0.14.0 · Descargada de GitHub'),
      (UpdateChannel.store, '0.14.0', 'v0.14.0 · Microsoft Store'),
      (UpdateChannel.amazon, '0.14.0', 'v0.14.0 · Tienda de Amazon'),
      (UpdateChannel.test, '', 'Versión de prueba'),
    ]) {
      await _pumpHelp(
        tester,
        television: false,
        info: BuildInfo(
          version: AppVersion.tryParse(version),
          channel: channel,
        ),
      );
      expect(find.text(text), findsOneWidget);
    }
  });
}
