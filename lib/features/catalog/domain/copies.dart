import 'package:streamora/features/catalog/domain/trending.dart';
import 'package:streamora/shared/text_normalizer.dart';

/// Picture quality read from a provider title.
enum VideoQuality {
  /// 4K / UHD / 2160p.
  uhd('4K'),

  /// Full HD / 1080p.
  fhd('Full HD'),

  /// HD / 720p.
  hd('HD'),

  /// Standard definition.
  sd('SD');

  new(this.label);

  /// Short label shown to the user.
  final String label;
}

final _qualityPatterns = <VideoQuality, RegExp>{
  VideoQuality.uhd: RegExp(r'\b(?:4k|uhd|2160p?)\b', caseSensitive: false),
  VideoQuality.fhd: RegExp(
    r'\b(?:fhd|full ?hd|1080p?)\b',
    caseSensitive: false,
  ),
  VideoQuality.hd: RegExp(r'\b(?:hd|720p?)\b', caseSensitive: false),
  VideoQuality.sd: RegExp(r'\b(?:sd|480p?)\b', caseSensitive: false),
};

const _qualityWords =
    '4k|uhd|2160p?|fhd|full ?hd|1080p?|hd|720p?|sd|480p?|hdr10|hdr|hevc';
final _bracketTags = RegExp(r'\[[^\]]*\]');
final _qualityInParens = RegExp(
  '\\(\\s*(?:$_qualityWords)\\s*\\)',
  caseSensitive: false,
);
final _qualityWord = RegExp('\\b(?:$_qualityWords)\\b', caseSensitive: false);
final _trailingYear = RegExp(r'\s*\((?:19|20)\d{2}\)\s*$');
final _yearInBrackets = RegExp(r'\(((?:19|20)\d{2})\)');
final _edgeSeparators = RegExp(r'^[\s\-|:·]+|[\s\-|:·]+$');
final _spaces = RegExp(r'\s+');

/// Quality tag in [title], or null when it has none.
VideoQuality? qualityOfTitle(String title) {
  for (final MapEntry(:key, :value) in _qualityPatterns.entries) {
    if (value.hasMatch(title)) return key;
  }
  return null;
}

/// [title] without quality tags or a trailing year in brackets.
String cleanTitle(String title) {
  final cleaned = title
      .replaceAll(_bracketTags, ' ')
      .replaceAll(_trailingYear, '')
      .replaceAll(_qualityInParens, ' ')
      .replaceAll(_qualityWord, ' ')
      .replaceAll(_spaces, ' ')
      .replaceAll(_edgeSeparators, '');
  return cleaned.isEmpty ? title.trim() : cleaned;
}

/// Year written in brackets in [title], like "(2025)".
String? yearInTitle(String title) =>
    _yearInBrackets.firstMatch(title)?.group(1);

int _rank(VideoQuality? quality) =>
    quality?.index ?? VideoQuality.values.length;

/// Copies of one title (for example its 4K and HD versions).
class CopyGroup<T> {
  /// Creates a group; [copies] go best quality first.
  const new(this.copies);

  /// The copies, best quality first.
  final List<T> copies;

  /// The copy shown by default.
  T get best => copies.first;
}

/// Groups [items] that are copies of the same title.
List<CopyGroup<T>> groupCopies<T>(
  Iterable<T> items, {
  required String Function(T item) titleOf,
  required String? Function(T item) yearOf,
}) {
  final drafts = <({String? year, List<T> copies})>[];
  final byKey = <String, List<int>>{};
  for (final item in items) {
    final title = titleOf(item);
    final matchKey = trendingMatchKey(title);
    final key = matchKey.isEmpty ? title.trim().toLowerCase() : matchKey;
    final given = yearOf(item)?.trim();
    final year = (given == null || given.isEmpty) ? yearInTitle(title) : given;
    final candidates = byKey[key] ?? const <int>[];
    int? target;
    for (final i in candidates) {
      final other = drafts[i].year;
      if (year != null && other == year) {
        target = i;
        break;
      }
      if (target == null && (year == null || other == null)) target = i;
    }
    if (target == null) {
      byKey.putIfAbsent(key, () => []).add(drafts.length);
      drafts.add((year: year, copies: [item]));
    } else {
      final draft = drafts[target];
      draft.copies.add(item);
      if (draft.year == null && year != null) {
        drafts[target] = (year: year, copies: draft.copies);
      }
    }
  }
  return [for (final d in drafts) CopyGroup(_byQuality(d.copies, titleOf))];
}

/// Groups live channels that are copies of one channel in different
/// qualities ("La 1 HD", "La 1 HD 1080"), best quality first. Groups keep
/// the order in which each channel first appears.
List<CopyGroup<T>> groupChannelCopies<T>(
  Iterable<T> items, {
  required String Function(T item) titleOf,
}) {
  final groups = <String, List<T>>{};
  for (final item in items) {
    final title = titleOf(item);
    final key = TextNormalizer.normalize(cleanTitle(title));
    groups.putIfAbsent(key, () => []).add(item);
  }
  return [
    for (final copies in groups.values) CopyGroup(_byQuality(copies, titleOf)),
  ];
}

/// [copies] best quality first, keeping their order within a quality.
List<T> _byQuality<T>(List<T> copies, String Function(T item) titleOf) {
  // Most titles have a single copy: skip the quality patterns for them.
  if (copies.length < 2) return copies;
  // Ranks are read once per copy; the comparator runs many more times.
  final ranked = [
    for (var i = 0; i < copies.length; i++)
      (
        index: i,
        rank: _rank(qualityOfTitle(titleOf(copies[i]))),
        copy: copies[i],
      ),
  ]..sort((a, b) {
    final byRank = a.rank.compareTo(b.rank);
    return byRank != 0 ? byRank : a.index.compareTo(b.index);
  });
  return [for (final entry in ranked) entry.copy];
}
