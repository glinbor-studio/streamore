import 'package:meta/meta.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/shared/text_normalizer.dart';

/// Category and text filter applied to a section.
@immutable
class CatalogQuery {
  /// Creates a query. Both parts are optional.
  const new({this.categoryId, this.text = ''});

  /// Selected category, or null for all.
  final int? categoryId;

  /// Raw search text.
  final String text;

  /// True when the query does not filter anything.
  bool get isEmpty => categoryId == null && text.trim().isEmpty;

  /// Copy with a different category (null clears it).
  CatalogQuery withCategory(int? id) =>
      CatalogQuery(categoryId: id, text: text);

  /// Copy with different search text.
  CatalogQuery withText(String value) =>
      CatalogQuery(categoryId: categoryId, text: value);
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

/// Days after which recency alone halves a title's trend score.
const _trendHalfLifeDays = 14.0;

/// Rating used for titles the provider did not rate (the middle of 0-10).
const _defaultRating = 5.0;

/// Age in days of a title for the trend score, or null when unknown.
///
/// Uses the added date. With [ageReuploads], a title released more than a
/// year before it was added (an old film uploaded again) is aged by its
/// release instead. Without an added date, the middle of the release year
/// stands in.
double? _trendAgeDays(
  DateTime now,
  DateTime? addedAt,
  int? year, {
  required bool ageReuploads,
}) {
  double daysSince(DateTime date) =>
      now.difference(date).inHours / Duration.hoursPerDay;

  final releaseAge = year == null ? null : daysSince(DateTime.utc(year, 7));
  if (addedAt == null) return releaseAge;
  final addedAge = daysSince(addedAt);
  if (releaseAge == null || !ageReuploads) return addedAge;
  return addedAge > releaseAge - 365 ? addedAge : releaseAge - 365;
}

/// Returns a copy of [items] ordered by trend: what is new and well rated
/// first.
///
/// The provider gives no view counts, so the score combines how recently the
/// title arrived ([addedAtOf]) and its 0-10 rating ([ratingOf]; unrated
/// titles count as 5): the rating divided by `1 + age / 14 days`.
///
/// [yearOf] stands in when there is no added date and, with [ageReuploads]
/// (for movies), keeps an old film uploaded again from counting as new; leave
/// it off for series, whose added date is their last episode. Titles without
/// any date go last. Ties fall back to the title. Does not modify [items]. Run
/// once when a section is loaded; filtering preserves this order.
List<T> sortEntriesByTrend<T extends CatalogEntry>(
  List<T> items, {
  required DateTime now,
  required DateTime? Function(T entry) addedAtOf,
  required double? Function(T entry) ratingOf,
  required String? Function(T entry) yearOf,
  bool ageReuploads = true,
}) {
  double score(T entry) {
    final age = _trendAgeDays(
      now,
      addedAtOf(entry),
      releaseYear(yearOf(entry)),
      ageReuploads: ageReuploads,
    );
    if (age == null) return -1;
    final rating = (ratingOf(entry) ?? _defaultRating).clamp(0, 10);
    return rating / (1 + (age < 0 ? 0 : age) / _trendHalfLifeDays);
  }

  final scored = [for (final item in items) (item: item, score: score(item))]
    ..sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : _compareTitle(a.item, b.item);
    });
  return [for (final entry in scored) entry.item];
}

/// Returns the entries of [items] that satisfy [query].
///
/// A linear scan over precomputed search keys: no allocations per item.
List<T> filterEntries<T extends CatalogEntry>(
  List<T> items,
  CatalogQuery query,
) {
  if (query.isEmpty) return items;
  final needle = TextNormalizer.normalize(query.text);
  final category = query.categoryId;
  return [
    for (final item in items)
      if ((category == null || item.categoryId == category) &&
          (needle.isEmpty || item.searchKey.contains(needle)))
        item,
  ];
}
