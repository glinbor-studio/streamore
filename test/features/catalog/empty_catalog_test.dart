import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/movies_screen.dart';
import 'package:streamora/features/catalog/presentation/series_screen.dart';

class _EmptyRepository extends DemoCatalogRepository {
  new()
    : super(
        () =>
            Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
      );

  @override
  Future<List<Movie>> movies() async => const [];

  @override
  Future<List<Series>> series() async => const [];
}

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  required bool isM3u,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        catalogRepositoryProvider.overrideWithValue(_EmptyRepository()),
        isM3uCatalogProvider.overrideWithValue(isM3u),
        trendingSourceProvider.overrideWithValue(null),
      ],
      child: MaterialApp(home: Scaffold(body: screen)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an M3U playlist without movies says so', (tester) async {
    await _pump(tester, const MoviesScreen(), isM3u: true);
    expect(find.text('Tu lista no incluye películas.'), findsOneWidget);
  });

  testWidgets('an M3U playlist without series says so', (tester) async {
    await _pump(tester, const SeriesScreen(), isM3u: true);
    expect(find.text('Tu lista no incluye series.'), findsOneWidget);
  });

  testWidgets('an Xtream catalog without movies keeps its message', (
    tester,
  ) async {
    await _pump(tester, const MoviesScreen(), isM3u: false);
    expect(find.text('No hay películas disponibles.'), findsOneWidget);
  });

  testWidgets('an Xtream catalog without series keeps its message', (
    tester,
  ) async {
    await _pump(tester, const SeriesScreen(), isM3u: false);
    expect(find.text('No hay series disponibles.'), findsOneWidget);
  });
}
