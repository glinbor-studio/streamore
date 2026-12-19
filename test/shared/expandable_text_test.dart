import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/widgets/expandable_text.dart';

Future<void> _pump(WidgetTester tester, String text) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: 300, child: ExpandableText(text)),
      ),
    ),
  ),
);

int _maxLines(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('expandable-text'))).maxLines ??
    -1;

void main() {
  testWidgets('long text shows three lines and a "Más" button', (tester) async {
    await _pump(tester, 'Una frase larga de sinopsis. ' * 30);

    expect(_maxLines(tester), 3);
    expect(find.text('Más'), findsOneWidget);
    // The button lines up with the text it opens.
    expect(
      tester.getTopLeft(find.text('Más')).dx,
      tester.getTopLeft(find.byKey(const Key('expandable-text'))).dx,
    );

    await tester.tap(find.text('Más'));
    await tester.pump();
    expect(_maxLines(tester), -1);
    expect(find.text('Menos'), findsOneWidget);
  });

  testWidgets('short text has no button', (tester) async {
    await _pump(tester, 'Corta.');

    expect(find.text('Más'), findsNothing);
  });
}
