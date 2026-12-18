# Design

- Domain (`lib/features/catalog/domain/trending.dart`): `TrendingTitle`, the `TrendingSource` port, and pure `trendingMatchKey` / `matchTrending`. The catalog is indexed by match key once (O(n)); each trending title takes the first catalog entry with that key whose year fits, so 4K/HD copies appear once.
- Data (`lib/features/catalog/data/tmdb_trending_source.dart`): thin `http` client for `GET /3/trending/{movie|tv}/week?language=es-ES&page=N` with a Bearer read token. No TMDB package: the only Dart client found is GPL-3.0 and the app needs two endpoints.
- Presentation: `trendingSourceProvider` (null by default), `trendingMoviesProvider` / `trendingSeriesProvider` (non-autoDispose, so one fetch per session; errors become an empty list), and `TrendingMoviesRow` / `TrendingSeriesRow` placed after "Seguir viendo" when the query is empty.
- App composition: `buildTrendingSource` returns a TMDB source only for an Xtream session and a non-empty `TMDB_READ_TOKEN` compile-time define.
- Release workflow passes the secret to the Android and Windows builds; CI builds stay without it.
