import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/category_picker.dart';

/// The typed text sits in the vertical middle of its box.
void _expectCentred(WidgetTester tester, Finder field) {
  final box = tester.getRect(
    find.descendant(of: field, matching: find.byType(InputDecorator)),
  );
  final text = tester.getRect(
    find.descendant(of: field, matching: find.byType(EditableText)),
  );
  expect(
    (text.center.dy - box.center.dy).abs(),
    lessThan(1.5),
    reason: 'text $text in box $box',
  );
}

void main() {
  // The field border of the app is not an outline, and Flutter puts the
  // text of such fields at the top unless told otherwise.
  testWidgets('the section search keeps its text in the middle', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SearchField(
            initialText: 'shark',
            onChanged: (_) {},
            hint: 'Buscar',
          ),
        ),
      ),
    );

    _expectCentred(tester, find.byType(SearchField));
  });

  testWidgets('the category search keeps its text in the middle', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Center(
            child: CategoryPicker(
              categories: const [(id: 1, name: 'Acción')],
              selectedId: null,
              onSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('category-picker')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('category-search')), 'acc');
    await tester.pump();

    _expectCentred(tester, find.byKey(const Key('category-search')));
  });
}
