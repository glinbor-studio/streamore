import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/player/presentation/keyboard_reveal.dart';

void main() {
  testWidgets('Tab hovers the controls like a mouse would, then leaves', (
    tester,
  ) async {
    var enters = 0;
    var hovers = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: KeyboardRevealsControls(
          // Like media_kit's desktop controls: a mouse region that
          // shows the buttons, around a focused node.
          child: MouseRegion(
            onEnter: (_) => enters++,
            onHover: (_) => hovers++,
            child: const Focus(autofocus: true, child: SizedBox.expand()),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(enters, 1);
    expect(hovers, greaterThanOrEqualTo(1));

    // Each Tab keeps the controls up.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(hovers, greaterThanOrEqualTo(2));

    // Leaving the player removes the pretend mouse.
    await tester.pumpWidget(const SizedBox());
    expect(RendererBinding.instance.mouseTracker.mouseIsConnected, isFalse);
  });

  testWidgets('other keys do not move the pretend mouse', (tester) async {
    var enters = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: KeyboardRevealsControls(
          child: MouseRegion(
            onEnter: (_) => enters++,
            child: const Focus(autofocus: true, child: SizedBox.expand()),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    expect(enters, 0);
  });
}
