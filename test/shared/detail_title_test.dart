import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/detail_parts.dart';

void main() {
  Future<TextStyle> styleAt(WidgetTester tester, Size size) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Scaffold(body: DetailTitle('Puerto de medianoche')),
      ),
    );
    return tester
        .widget<RichText>(
          find.descendant(
            of: find.byType(DetailTitle),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!;
  }

  testWidgets('the title stands well above the section titles', (tester) async {
    final section = AppTheme.dark().textTheme.titleLarge!.fontSize ?? 22;

    final phone = await styleAt(tester, const Size(412, 892));
    expect(phone.fontSize, greaterThanOrEqualTo(section * 1.4));
    // The heaviest weight bundled with the app.
    expect(phone.fontWeight, FontWeight.w800);
    expect(phone.fontFamily, 'Archivo');

    final wide = await styleAt(tester, const Size(1280, 800));
    expect(wide.fontSize, greaterThan(phone.fontSize!));
  });
}
