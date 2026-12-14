import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/movies_screen.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/layout.dart';

void main() {
  testWidgets('EmptyView can offer an action', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmptyView(
            message: 'Nada por aquí',
            icon: Icons.search_off,
            actionLabel: 'Limpiar búsqueda',
            onAction: () => taps++,
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.search_off), findsOneWidget);
    await tester.tap(find.text('Limpiar búsqueda'));
    expect(taps, 1);
  });

  testWidgets('EmptyView without an action stays plain', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: EmptyView(message: 'Nada por aquí')),
      ),
    );

    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('a search without results can be cleared in one tap', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          catalogRepositoryProvider.overrideWithValue(
            DemoCatalogRepository(
              () => Future.syncValue(
                File('assets/demo/demo.json').readAsStringSync(),
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: MoviesScreen())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PosterCard), findsWidgets);

    await tester.enterText(find.byType(TextFormField), 'zzzz-no-existe');
    await tester.pumpAndSettle();
    expect(find.byType(PosterCard), findsNothing);
    expect(find.byIcon(Icons.search_off), findsOneWidget);

    await tester.tap(find.text('Limpiar búsqueda'));
    await tester.pumpAndSettle();

    expect(find.byType(PosterCard), findsWidgets);
    final field = tester.widget<TextFormField>(find.byType(TextFormField));
    expect(field.controller?.text ?? '', isEmpty);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );
  });
}
