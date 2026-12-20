import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/trending.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';

class _Repository extends DemoCatalogRepository {
  new(this.gate)
    : super(
        () =>
            Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
      );

  final Completer<void> gate;

  @override
  Future<List<Movie>> movies() async {
    await gate.future;
    return [Movie(id: 1, title: 'Wicked (2024)', year: '2024')];
  }
}

class _Source implements TrendingSource {
  bool moviesAsked = false;

  @override
  Future<List<TrendingTitle>> movies() async {
    moviesAsked = true;
    return const [
      TrendingTitle(tmdbId: 1, rank: 0, title: 'Wicked', year: 2024),
    ];
  }

  @override
  Future<List<TrendingTitle>> series() async => const [];
}

void main() {
  test('trending is requested before the catalog finishes loading', () async {
    final gate = Completer<void>();
    final source = _Source();
    final container = ProviderContainer(
      overrides: [
        catalogRepositoryProvider.overrideWithValue(_Repository(gate)),
        trendingSourceProvider.overrideWithValue(source),
      ],
    );
    addTearDown(container.dispose);

    // Keep the provider alive while the catalog is still gated.
    container.listen(trendingMoviesProvider, (_, _) {});
    final future = container.read(trendingMoviesProvider.future);
    // The catalog is still gated, but TMDB has already been asked.
    await Future<void>.delayed(Duration.zero);
    expect(source.moviesAsked, isTrue);

    gate.complete();
    final movies = await future;
    expect(movies.map((m) => m.title), ['Wicked (2024)']);
  });
}
