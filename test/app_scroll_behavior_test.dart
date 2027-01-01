import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/main.dart';

void main() {
  testWidgets('two fingers on a touchpad scroll a row', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: ListView.builder(
            controller: controller,
            scrollDirection: Axis.horizontal,
            itemCount: 50,
            itemBuilder: (_, i) => SizedBox(width: 200, child: Text('$i')),
          ),
        ),
      ),
    );

    final pointer = TestPointer(1, PointerDeviceKind.trackpad);
    final centre = tester.getCenter(find.byType(ListView));
    await tester.sendEventToBinding(pointer.panZoomStart(centre));
    await tester.sendEventToBinding(
      pointer.panZoomUpdate(centre, pan: const Offset(-300, 0)),
    );
    await tester.sendEventToBinding(pointer.panZoomEnd());
    await tester.pumpAndSettle();

    expect(controller.offset, greaterThan(100));
  });
}
