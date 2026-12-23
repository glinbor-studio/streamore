import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/download_button.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/data/tmdb_trending_source.dart';
import 'package:streamora/features/catalog/data/xtream_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/cached_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/catalog_repository.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/catalog/domain/trending.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';

/// Builds the catalog repository that matches the current auth session.
CatalogRepository buildCatalogRepository(Ref ref) {
  final session = ref.watch(authControllerProvider).value;
  return CachedCatalogRepository(switch (session) {
    XtreamSession(:final credentials) => XtreamCatalogRepository(credentials),
    DemoSession() => DemoCatalogRepository(),
    null => throw StateError('No active session'),
  });
}

/// TMDB API read access token, injected at build time from a CI secret
/// (`--dart-define=TMDB_READ_TOKEN=...`). Empty in local and CI builds
/// without it, which turns the "Tendencias" row off.
const tmdbReadToken = String.fromEnvironment('TMDB_READ_TOKEN');

/// Builds the trending source: TMDB for a provider session when the build has
/// a token, none otherwise (the Demo catalog has nothing to match).
TrendingSource? buildTrendingSource(Ref ref, {String token = tmdbReadToken}) {
  if (token.isEmpty) return null;
  final session = ref.watch(authControllerProvider).value;
  return session is XtreamSession ? TmdbTrendingSource(token: token) : null;
}

/// Account whose hidden live categories apply, from the session:
/// derived from server+username (no password) for a provider account,
/// the demo selection in Demo Mode. The selection itself is stored
/// per account and survives signing out.
String buildHiddenLiveCategoriesAccountKey(Ref ref) {
  final session = ref.watch(authControllerProvider).value;
  return switch (session) {
    XtreamSession(:final credentials) => hiddenLiveCategoriesAccountKey(
      server: credentials.server,
      username: credentials.username,
    ),
    DemoSession() => demoHiddenLiveCategoriesAccountKey,
    null => 'signed-out',
  };
}

/// Wires features together. This is the only place that knows several
/// features at once.
final List<Override> appOverrides = [
  catalogRepositoryProvider.overrideWith(buildCatalogRepository),
  hiddenLiveCategoriesAccountKeyProvider.overrideWith(
    buildHiddenLiveCategoriesAccountKey,
  ),
  trendingSourceProvider.overrideWith(buildTrendingSource),
  downloadButtonBuilderProvider.overrideWithValue((target) {
    final item = downloadItemOf(target);
    return item == null
        ? const SizedBox.shrink()
        : DownloadButton(item: item, compact: true);
  }),
  localFileLookupProvider.overrideWith(
    (ref) =>
        (key) => ref.read(downloadManagerProvider).localPath(key),
  ),
];
