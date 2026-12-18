# Design

- Pure function `sortEntriesByTrend` in `lib/features/catalog/domain/catalog_query.dart`, next to the other sort helpers. It takes `now` so tests are deterministic.
- `catalogClockProvider` supplies `now`; `moviesProvider` and `seriesListProvider` sort once on load, and category or text filters keep that order (unchanged `filterEntries`).
- Score: `rating / (1 + ageDays / 14)`. The age is the added date; for movies, `release - 365 days` when that is older (re-uploaded classics); for series this is off (`ageReuploads: false`) because their added date is the last episode. Without an added date, the middle of the release year. No date at all ranks last; ties fall back to the title.
