# Tasks
1. [x] Document the change in `openspec/changes/20-trending-loading`
2. [x] Tests first: TMDB pages requested in parallel with stable rank,
       trending requested before the catalog finishes, skeleton row while
       loading and none without a source
3. [x] Data: fetch the TMDB pages in parallel in `TmdbTrendingSource`
4. [x] Presentation: start the trending fetch alongside the catalog in
       the trending providers
5. [x] Presentation: skeleton row with reserved height and fade-in in
       `trending_row.dart`
6. [ ] Verify `flutter analyze --fatal-infos` and `flutter test` (CI)
7. [ ] Open PR and merge after owner confirmation
