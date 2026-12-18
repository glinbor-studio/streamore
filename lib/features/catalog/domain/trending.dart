import 'package:meta/meta.dart';
import 'package:streamora/features/catalog/domain/catalog_query.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/shared/text_normalizer.dart';

/// A title from an external trending list, best first.
@immutable
class TrendingTitle {
  /// Creates a trending entry.
  const new({
    required this.tmdbId,
    required this.rank,
    required this.title,
    this.originalTitle,
    this.year,
  });

  /// Id in the source (TMDB).
  final int tmdbId;

  /// Position in the trending list, 0 for the top title.
  final int rank;

  /// Localised title (Spanish when available).
  final String title;

  /// Title in the original language, when known.
  final String? originalTitle;

  /// Release year (first air year for series), when known.
  final int? year;
}

/// Source of what is trending now. Only downloads public lists: catalog data
/// never leaves the device.
abstract interface class TrendingSource {
  /// Trending movies, best first.
  Future<List<TrendingTitle>> movies();

  /// Trending series, best first.
  Future<List<TrendingTitle>> series();
}

final _bracketed = RegExp(r'\[[^\]]*\]|\([^)]*\)');
final _languagePrefix = RegExp(r'^[a-z]{2,3}\s*[|:\-]\s+');
final _seasonMarker = RegExp(
  r'\b(?:temporada|season)\s*\d+\b|\b[st]\d{1,2}(?:e\d{1,3})?\b',
);
final _qualityTag = RegExp(
  r'\b(?:4k|uhd|fhd|hd|sd|hdr|hdr10|dv|2160p|1080p|720p|3d|hevc|x265|multi|'
  r'dual|lat|latino|cast|castellano|vose|vos|subs?)\b',
);
final _nonWord = RegExp('[^a-z0-9 ]+');
final _spaces = RegExp(r'\s+');
final _leadingArticle = RegExp('^(?:el|la|los|las|lo|the) ');

/// Comparable form of a title: lowercase, no accents, punctuation, quality
/// tags, language prefixes, years, season markers or leading article.
String trendingMatchKey(String title) {
  var key = TextNormalizer.normalize(title)
      .replaceAll(_bracketed, ' ')
      .replaceFirst(_languagePrefix, '');
  key = key
      .replaceAll(_nonWord, ' ')
      .replaceAll(_seasonMarker, ' ')
      .replaceAll(_qualityTag, ' ')
      .replaceAll(_spaces, ' ')
      .trim();
  return key.replaceFirst(_leadingArticle, '');
}

/// Catalog entries that appear in [trending], in trending order.
///
/// Titles match by [trendingMatchKey] of the localised or original title. When
/// both years are known they must be within one year, so remakes stay apart;
/// with [laterYearsMatch] (series, whose provider year is often the latest
/// season) a later catalog year also matches. Each trending title takes the
/// first matching entry in [catalog] order, so copies such as 4K and HD
/// appear once, even when several trending entries share the title. Returns at
/// most [limit] entries.
List<T> matchTrending<T extends CatalogEntry>(
  List<TrendingTitle> trending,
  List<T> catalog, {
  required String? Function(T entry) yearOf,
  bool laterYearsMatch = false,
  int limit = 20,
}) {
  final byKey = <String, List<T>>{};
  for (final entry in catalog) {
    final key = trendingMatchKey(entry.title);
    if (key.isNotEmpty) (byKey[key] ??= []).add(entry);
  }

  int? yearOfEntry(T entry) =>
      releaseYear(yearOf(entry)) ?? releaseYear(entry.title);

  bool yearFits(T entry, int? wanted) {
    final year = yearOfEntry(entry);
    if (year == null || wanted == null) return true;
    if (laterYearsMatch && year >= wanted) return true;
    return (year - wanted).abs() <= 1;
  }

  // Copies of one title (4K, HD...) share key and year: once one is shown,
  // the others are skipped even if another trending entry matches them.
  final shown = <String>{};
  String identity(String key, T entry) => '$key|${yearOfEntry(entry)}';
  final result = <T>[];
  final ordered = [...trending]..sort((a, b) => a.rank.compareTo(b.rank));
  for (final t in ordered) {
    if (result.length >= limit) break;
    final keys = {
      trendingMatchKey(t.title),
      if (t.originalTitle != null) trendingMatchKey(t.originalTitle!),
    };
    for (final key in keys) {
      final match = (byKey[key] ?? <T>[])
          .where((entry) => yearFits(entry, t.year))
          .firstOrNull;
      if (match == null) continue;
      if (shown.add(identity(key, match))) result.add(match);
      break;
    }
  }
  return result;
}
