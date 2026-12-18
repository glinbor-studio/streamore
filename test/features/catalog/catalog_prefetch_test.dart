import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/movies_screen.dart';
import 'package:streamora/features/catalog/presentation/series_screen.dart';

Future<void> _pump(WidgetTester tester, Widget screen) async {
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
      child: MaterialApp(home: Scaffold(body: screen)),
    ),
  );
  await tester.pumpAndSettle();
}

ScrollCacheExtent? _cacheExtent(WidgetTester tester) => tester
    .widget<CustomScrollView>(find.byType(CustomScrollView).first)
    .scrollCacheExtent;

void main() {
  // Posters one screen below the fold are built ahead of time, so their
  // artwork is already loading when a fast scroll brings them into view.
  testWidgets('the movie grid prepares one extra screen of posters', (
    tester,
  ) async {
    await _pump(tester, const MoviesScreen());
    expect(_cacheExtent(tester), const ScrollCacheExtent.viewport(1));
  });

  testWidgets('the series grid prepares one extra screen of posters', (
    tester,
  ) async {
    await _pump(tester, const SeriesScreen());
    expect(_cacheExtent(tester), const ScrollCacheExtent.viewport(1));
  });
}
