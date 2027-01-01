import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/selector_tile.dart';

void main() {
  testWidgets('selected tile is checked and tinted like Categorías', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Column(
            children: [
              SelectorTile(label: 'Full HD', selected: true, onTap: () {}),
              SelectorTile(label: 'HD', onTap: () {}),
            ],
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.check), findsOneWidget);
    final materials = tester.widgetList<Material>(find.byType(Material));
    expect(materials.any((m) => m.color == AppColors.selectedTint), isTrue);
    expect(materials.any((m) => m.color == AppColors.surfaceHigh), isTrue);
    // A white outline is the focus ring's; the selected tile has none.
    for (final m in materials.where((m) => m.shape != null)) {
      final side = (m.shape! as RoundedRectangleBorder).side;
      expect(side.color, isNot(AppColors.fill));
    }
  });

  testWidgets('disabled tile does not run its tap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SelectorTile(
            label: 'Subir',
            enabled: false,
            onTap: () => taps++,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Subir'));
    expect(taps, 0);
  });
}
