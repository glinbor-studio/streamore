import 'package:meta/meta.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/shared/text_normalizer.dart';

/// Category and text filter applied to a section.
@immutable
class CatalogQuery {
  /// Creates a query. Every part is optional.
  const new({this.categoryId, this.text = '', this.browseAll = false});

  /// Selected category, or null for all.
  final int? categoryId;

  /// Raw search text.
  final String text;

  /// True when the whole catalog is shown as a grid instead of the home
  /// rows. It filters nothing.
  final bool browseAll;

  /// True when the section shows its home: no filter and no full grid.
  bool get isEmpty => categoryId == null && text.trim().isEmpty && !browseAll;

  /// Copy with a different category (null clears it); leaves the full grid.
  CatalogQuery withCategory(int? id) =>
      CatalogQuery(categoryId: id, text: text);

  /// Copy with different search text.
  CatalogQuery withText(String value) =>
      CatalogQuery(categoryId: categoryId, text: value, browseAll: browseAll);

  /// Copy that shows the whole catalog as a grid.
  CatalogQuery withBrowseAll() =>
      CatalogQuery(categoryId: categoryId, text: text, browseAll: true);
}

/// Compares titles ignoring case and accents.
int _compareTitle(CatalogEntry a, CatalogEntry b) {
  final byTitle = TextNormalizer.normalize(a.title)
      .compareTo(TextNormalizer.normalize(b.title));
  return byTitle != 0 ? byTitle : a.title.compareTo(b.title);
}

final _yearPattern = RegExp(r'\b(?:19|20)\d{2}\b');

/// Extracts a year such as `2024` from values like `2024`, `2023-2024` or
/// `Desde 2022`. Returns null when there is none.
int? releaseYear(String? value) {
  final match = _yearPattern.firstMatch(value?.trim() ?? '');
  return match == null ? null : int.tryParse(match.group(0)!);
}

/// Compares [a] and [b] by year (newest first), then by title.
int _compareYear<T extends CatalogEntry>(
  T a,
  T b,
  String? Function(T entry) yearOf,
) {
  final aYear = releaseYear(yearOf(a)) ?? -1;
  final bYear = releaseYear(yearOf(b)) ?? -1;
  final byYear = bYear.compareTo(aYear);
  return byYear != 0 ? byYear : _compareTitle(a, b);
}

/// Returns a copy of [items] sorted by year, newest first.
///
/// [yearOf] reads the year of an entry. Entries without a usable year go last,
/// and entries from the same year are sorted by title. Does not modify
/// [items]. Run once when a section is loaded; filtering preserves this order.
List<T> sortEntriesByYear<T extends CatalogEntry>(
  List<T> items,
  String? Function(T entry) yearOf,
) {
  final result = [...items]..sort((a, b) => _compareYear(a, b, yearOf));
  return result;
}

/// Returns a copy of [items] sorted by catalog arrival date, newest first.
///
/// [addedAtOf] reads the date. Entries without a date go last; entries added
/// on the same date fall back to [yearOf] (when given) and then to the title.
/// Does not modify [items]. Run once when a section is loaded; filtering
/// preserves this order.
List<T> sortEntriesByAddedAt<T extends CatalogEntry>(
  List<T> items,
  DateTime? Function(T entry) addedAtOf, {
  String? Function(T entry)? yearOf,
}) {
  int fallback(T a, T b) =>
      yearOf == null ? _compareTitle(a, b) : _compareYear(a, b, yearOf);

  final result = [...items]
    ..sort((a, b) {
      final aDate = addedAtOf(a);
      final bDate = addedAtOf(b);
      if (aDate == null && bDate == null) return fallback(a, b);
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      final byDate = bDate.compareTo(aDate);
      return byDate != 0 ? byDate : fallback(a, b);
    });
  return result;
}

/// Returns the entries of [items] that satisfy [query].
///
/// A linear scan over precomputed search keys: no allocations per item.
/// A category filter matches an entry through any of its categories.
List<T> filterEntries<T extends CatalogEntry>(
  List<T> items,
  CatalogQuery query,
) {
  if (query.isEmpty) return items;
  final needle = TextNormalizer.normalize(query.text);
  final category = query.categoryId;
  return [
    for (final item in items)
      if ((category == null ||
              item.categoryId == category ||
              item.categoryIds.contains(category)) &&
          (needle.isEmpty || item.searchKey.contains(needle)))
        item,
  ];
}

/// [query] as Live should apply it with [hidden] categories: hiding
/// the selected category returns the filter to «Todas».
CatalogQuery effectiveLiveQuery(
  CatalogQuery query,
  HiddenLiveCategories hidden,
) {
  final category = query.categoryId;
  if (category == null || !hidden.isHidden(category)) return query;
  return CatalogQuery(text: query.text, browseAll: query.browseAll);
}

/// Live channels for [query] with [hidden] categories applied.
///
/// Browsing «Todas» drops the channels whose categories are all
/// hidden, so hiding actually cleans the grid. Searching still finds
/// them: hiding is about navigation, not blocking. A selected
/// category is visible by construction (see [effectiveLiveQuery]).
List<LiveChannel> filterLiveChannels(
  List<LiveChannel> items,
  CatalogQuery query,
  HiddenLiveCategories hidden,
) {
  final effective = effectiveLiveQuery(query, hidden);
  if (effective.categoryId != null || effective.text.trim().isNotEmpty) {
    return filterEntries(items, effective);
  }
  if (hidden.isEmpty) return items;
  return [
    for (final item in items)
      if (!hidden.hidesChannel(item)) item,
  ];
}
