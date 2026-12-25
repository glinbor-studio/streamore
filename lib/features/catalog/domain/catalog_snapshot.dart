/// Lists of the catalog that are kept on the device between launches.
enum CatalogSection {
  /// Live TV categories.
  liveCategories,

  /// Live channels.
  liveChannels,

  /// Movie categories.
  movieCategories,

  /// Movies.
  movies,

  /// Series categories.
  seriesCategories,

  /// Series.
  series,
}

/// Catalog lists of one account, as they were last downloaded.
abstract interface class CatalogSnapshotStore {
  /// The saved items of [section], or null when there is nothing usable.
  Future<List<Object>?> read(CatalogSection section);

  /// Saves [items] and returns whether they differ from what was saved.
  Future<bool> write(CatalogSection section, List<Object> items);
}
