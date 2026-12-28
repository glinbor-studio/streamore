import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/detail_parts.dart';

void main() {
  testWidgets('the back arrow is light on its dark scrim', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Scaffold(body: DetailBackButton()),
      ),
    );

    final arrow = tester.element(find.byIcon(Icons.arrow_back));
    expect(IconTheme.of(arrow).color, AppColors.text);
  });
}
