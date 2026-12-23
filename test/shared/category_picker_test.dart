import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/widgets/category_picker.dart';

const List<({int id, String name})> _categories = [
  (id: 1, name: 'CINE ACCIÓN'),
  (id: 2, name: 'CINE DEPORTES ESPAÑA'),
  (id: 3, name: 'CINE DEPORTES INTERNACIONAL'),
  (id: 4, name: 'CINE DRAMA'),
];

Future<List<int?>> _pump(
  WidgetTester tester, {
  int? selectedId,
  bool showingAll = false,
  VoidCallback? onFooterAction,
}) async {
  final picks = <int?>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: CategoryPicker(
            categories: _categories,
            selectedId: selectedId,
            showingAll: showingAll,
            onSelected: picks.add,
            footerActionLabel: onFooterAction == null
                ? null
                : 'Elegir qué categorías se ven',
            onFooterAction: onFooterAction,
          ),
        ),
      ),
    ),
  );
  return picks;
}

void main() {
  testWidgets('says Categorías and has no clear button without a filter', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text('Categorías'), findsOneWidget);
    expect(find.byKey(const Key('category-clear')), findsNothing);
  });

  testWidgets('opens a panel with every category and picks one', (
    tester,
  ) async {
    final picks = await _pump(tester);

    await tester.tap(find.byKey(const Key('category-picker')));
    await tester.pumpAndSettle();

    // The shared "Cine" prefix is dropped, as on the old chips.
    expect(find.text('Acción'), findsOneWidget);
    expect(find.text('Drama'), findsOneWidget);
    expect(find.byKey(const Key('category-all')), findsOneWidget);

    await tester.tap(find.text('Drama'));
    await tester.pumpAndSettle();

    expect(picks, [4]);
    expect(find.byKey(const Key('category-sheet')), findsNothing);
  });

  testWidgets('the panel search narrows the list', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('category-picker')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('category-search')), 'dep');
    await tester.pump();

    expect(find.text('Deportes España'), findsOneWidget);
    expect(find.text('Deportes Internacional'), findsOneWidget);
    expect(find.text('Acción'), findsNothing);
    expect(find.text('Drama'), findsNothing);
  });

  testWidgets('shows the chosen category and clears it with the cross', (
    tester,
  ) async {
    final picks = await _pump(tester, selectedId: 1);

    expect(find.text('Categorías'), findsNothing);
    expect(find.text('Acción'), findsOneWidget);

    await tester.tap(find.byKey(const Key('category-clear')));
    await tester.pump();

    expect(picks, [null]);
  });

  testWidgets('"Todas" in the panel clears the filter', (tester) async {
    final picks = await _pump(tester, selectedId: 1);

    await tester.tap(find.byKey(const Key('category-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('category-all')));
    await tester.pumpAndSettle();

    expect(picks, [null]);
  });

  testWidgets('the chosen category is marked in the panel', (tester) async {
    await _pump(tester, selectedId: 4);
    await tester.tap(find.byKey(const Key('category-picker')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('category-4')),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the footer action sits at the end and picks nothing', (
    tester,
  ) async {
    var footerTaps = 0;
    final picks = await _pump(tester, onFooterAction: () => footerTaps++);

    await tester.tap(find.byKey(const Key('category-picker')));
    await tester.pumpAndSettle();
    expect(find.text('Elegir qué categorías se ven'), findsOneWidget);

    await tester.tap(find.byKey(const Key('category-hide')));
    await tester.pumpAndSettle();

    expect(footerTaps, 1);
    expect(picks, isEmpty);
    expect(find.byKey(const Key('category-sheet')), findsNothing);
  });

  testWidgets('without a footer action the panel has none', (tester) async {
    await _pump(tester);

    await tester.tap(find.byKey(const Key('category-picker')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('category-hide')), findsNothing);
  });

  testWidgets('while the whole catalog shows it reads Todas and clears', (
    tester,
  ) async {
    final picks = await _pump(tester, showingAll: true);

    expect(find.text('Todas'), findsOneWidget);
    await tester.tap(find.byKey(const Key('category-clear')));
    await tester.pump();

    expect(picks, [null]);
  });
}
