import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/glass_header.dart';

void main() {
  testWidgets('blurs what scrolls under it instead of hiding it', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: GlassHeader(child: Text('Buscar'))),
    );

    expect(find.text('Buscar'), findsOneWidget);
    final filter = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
    expect(filter.filter, isA<ImageFilter>());
    final box = tester.widget<ColoredBox>(
      find.descendant(
        of: find.byType(GlassHeader),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(box.color.a, lessThan(1));
    expect(box.color.withValues(alpha: 1), AppColors.background);
  });
}
