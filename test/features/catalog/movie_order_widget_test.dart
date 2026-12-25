import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/movies_screen.dart';
import 'package:streamora/shared/widgets/cards.dart';

void main() {
  testWidgets(
    'the movie grid falls back to years when no added date is available',
    (tester) async {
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

      // The home rows are the provider categories; the whole catalog
      // grid is behind "Todas" in the category picker.
      await tester.tap(find.byKey(const Key('category-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('category-all')));
      await tester.pumpAndSettle();

      final cards = find.byType(PosterCard);
      expect(cards, findsWidgets);
      expect(tester.widget<PosterCard>(cards.at(0)).subtitle, contains('2025'));
      expect(tester.widget<PosterCard>(cards.at(1)).subtitle, contains('2025'));
    },
  );
}
