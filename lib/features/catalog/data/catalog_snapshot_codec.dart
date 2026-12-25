import 'dart:convert';

import 'package:streamora/features/catalog/domain/catalog_snapshot.dart';
import 'package:streamora/features/catalog/domain/media.dart';

/// Bumped when the saved shape changes; other versions are ignored.
const _version = 1;

/// Encodes [items] of [section] as text.
String encodeSnapshot(CatalogSection section, List<Object> items) =>
    jsonEncode({
      'version': _version,
      'items': [for (final item in items) _toJson(item)],
    });

/// Decodes text written by [encodeSnapshot].
///
/// Throws when the text is damaged; null when it is another version.
List<Object>? decodeSnapshot(CatalogSection section, String text) {
  final root = jsonDecode(text) as Map<String, dynamic>;
  if (root['version'] != _version) return null;
  final fromJson = switch (section) {
    CatalogSection.liveCategories ||
    CatalogSection.movieCategories ||
    CatalogSection.seriesCategories => _category,
    CatalogSection.liveChannels => _channel,
    CatalogSection.movies => _movie,
    CatalogSection.series => _series,
  };
  return [
    for (final item in root['items'] as List<dynamic>)
      fromJson(item as Map<String, dynamic>),
  ];
}

// Direct playback URLs are left out on purpose: they can embed
// credentials, and Xtream builds its URLs from the id.
Map<String, Object?> _toJson(Object item) => switch (item) {
  MediaCategory() => {'id': item.id, 'name': item.name},
  LiveChannel() => {
    'id': item.id,
    'title': item.title,
    'logo': ?item.logoUrl,
    'category': ?item.categoryId,
    if (item.categoryIds.length > 1) 'categories': item.categoryIds,
    'epg': ?item.epgChannelId,
  },
  Movie() => {
    'id': item.id,
    'title': item.title,
    'poster': ?item.posterUrl,
    'category': ?item.categoryId,
    'year': ?item.year,
    'added': ?item.addedAt?.millisecondsSinceEpoch,
    'rating': ?item.rating,
    'extension': item.extension,
    'plot': ?item.plot,
    'genre': ?item.genre,
  },
  Series() => {
    'id': item.id,
    'title': item.title,
    'cover': ?item.coverUrl,
    'backdrop': ?item.backdropUrl,
    'category': ?item.categoryId,
    'plot': ?item.plot,
    'genre': ?item.genre,
    'rating': ?item.rating,
    'year': ?item.year,
    'added': ?item.addedAt?.millisecondsSinceEpoch,
  },
  _ => throw ArgumentError('Unsupported catalog item'),
};

MediaCategory _category(Map<String, dynamic> json) =>
    MediaCategory(id: json['id'] as int, name: json['name'] as String);

LiveChannel _channel(Map<String, dynamic> json) => LiveChannel(
  id: json['id'] as int,
  title: json['title'] as String,
  logoUrl: json['logo'] as String?,
  categoryId: json['category'] as int?,
  categoryIds: (json['categories'] as List<dynamic>? ?? const []).cast<int>(),
  epgChannelId: json['epg'] as String?,
);

Movie _movie(Map<String, dynamic> json) => Movie(
  id: json['id'] as int,
  title: json['title'] as String,
  posterUrl: json['poster'] as String?,
  categoryId: json['category'] as int?,
  year: json['year'] as String?,
  addedAt: _date(json['added']),
  rating: (json['rating'] as num?)?.toDouble(),
  extension: json['extension'] as String,
  plot: json['plot'] as String?,
  genre: json['genre'] as String?,
);

Series _series(Map<String, dynamic> json) => Series(
  id: json['id'] as int,
  title: json['title'] as String,
  coverUrl: json['cover'] as String?,
  backdropUrl: json['backdrop'] as String?,
  categoryId: json['category'] as int?,
  plot: json['plot'] as String?,
  genre: json['genre'] as String?,
  rating: (json['rating'] as num?)?.toDouble(),
  year: json['year'] as String?,
  addedAt: _date(json['added']),
);

DateTime? _date(Object? value) => value is int
    ? DateTime.fromMillisecondsSinceEpoch(value, isUtc: true)
    : null;
