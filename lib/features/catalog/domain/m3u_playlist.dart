import 'package:meta/meta.dart';

/// What one playlist entry is, classified only by strong signals:
/// an explicit `type`/`tvg-type`, a `/movie/` or `/series/` playback
/// URL, or an episode pattern. The group name never classifies, so a
/// live group called «Cine» stays live.
enum M3uEntryKind {
  /// A live channel (the default when nothing says otherwise).
  live,

  /// A movie.
  movie,

  /// One episode of a series.
  episode,
}

/// One entry of an M3U playlist: a name, its attributes and the
/// playback URL. The URL can embed credentials: never log it.
@immutable
class M3uEntry {
  /// Creates an entry.
  const new({
    required this.name,
    required this.url,
    this.groups = const [],
    this.tvgId,
    this.logoUrl,
    this.type,
    this.season,
    this.episode,
    this.seriesId,
    this.seriesTitle,
  });

  /// Display name.
  final String name;

  /// Playback URL, already resolved against the playlist URL.
  final String url;

  /// Categories from `group-title`/`#EXTGRP`, in listed order.
  final List<String> groups;

  /// Guide identifier (`tvg-id`).
  final String? tvgId;

  /// Logo or poster (`tvg-logo`).
  final String? logoUrl;

  /// Explicit `type`/`tvg-type`, lowercased, when the list gives one.
  final String? type;

  /// Season from `tvg-season`, when given.
  final int? season;

  /// Episode number from `tvg-episode`, when given.
  final int? episode;

  /// Series grouping id (`tvg-serie`), when given.
  final String? seriesId;

  /// Series name (`serie-title`), when given.
  final String? seriesTitle;

  static final _episodePattern = RegExp(
    r'\bS(\d{1,2})E(\d{1,3})\b',
    caseSensitive: false,
  );

  /// Season/episode from the name pattern (`S01E02`), when present.
  ({int season, int episode})? get nameEpisode {
    final match = _episodePattern.firstMatch(name);
    if (match == null) return null;
    return (
      season: int.parse(match.group(1)!),
      episode: int.parse(match.group(2)!),
    );
  }

  /// Classification by strong signals only (see [M3uEntryKind]).
  M3uEntryKind get kind {
    switch (type) {
      case 'movie':
        return M3uEntryKind.movie;
      case 'series':
        return M3uEntryKind.episode;
      case final String _:
        // An explicit non-VOD type (live, radio, ...) wins over the
        // URL shape: the list said what this is.
        return M3uEntryKind.live;
      case null:
        break;
    }
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? '';
    if (path.contains('/series/')) return M3uEntryKind.episode;
    if (path.contains('/movie/')) return M3uEntryKind.movie;
    if (nameEpisode != null || (season != null && episode != null)) {
      return M3uEntryKind.episode;
    }
    return M3uEntryKind.live;
  }

  /// Series name for an episode entry: `serie-title`, else the name
  /// without its `SxxExx` pattern and trailing separators.
  String get cleanedSeriesTitle {
    final given = seriesTitle?.trim();
    if (given != null && given.isNotEmpty) return given;
    final cleaned = name
        .replaceAll(_episodePattern, '')
        .replaceAll(RegExp(r'[\s\-–—:·|]+$'), '')
        .trim();
    return cleaned.isEmpty ? name.trim() : cleaned;
  }
}

/// A parsed M3U playlist: its entries and the guide URLs its header
/// declares (`url-tvg`/`x-tvg-url`).
@immutable
class M3uPlaylist {
  /// Creates a playlist.
  const new({required this.entries, this.epgUrls = const []});

  /// Parses [text]. Tolerant by design: BOM, CRLF, attributes in any
  /// order, unknown tags and broken entries never sink the list.
  /// Relative playback URLs resolve against [base] (the final
  /// playlist URL after redirects). Entries whose URL is not
  /// http/https are dropped; the player whitelist stays as it is.
  factory parse(String text, {Uri? base}) {
    final entries = <M3uEntry>[];
    final epgUrls = <String>[];
    Map<String, String>? pendingAttrs;
    String? pendingName;
    String? pendingGroup;

    void addEntry(String rawUrl) {
      final resolved = _resolve(rawUrl.trim(), base);
      if (resolved == null) return;
      final attrs = pendingAttrs ?? const <String, String>{};
      final name = (pendingName ?? '').trim();
      entries.add(
        M3uEntry(
          name: name.isEmpty ? _nameFromUrl(resolved) : name,
          url: resolved,
          groups: _groups(attrs['group-title'], pendingGroup),
          tvgId: _clean(attrs['tvg-id']),
          logoUrl: _resolveLogo(attrs['tvg-logo'] ?? attrs['logo'], base),
          type: _clean(attrs['type'] ?? attrs['tvg-type'])?.toLowerCase(),
          season: int.tryParse(attrs['tvg-season'] ?? ''),
          episode: int.tryParse(attrs['tvg-episode'] ?? ''),
          seriesId: _clean(attrs['tvg-serie']),
          seriesTitle: _clean(attrs['serie-title']),
        ),
      );
    }

    for (final rawLine in text.split('\n')) {
      final line = rawLine.replaceAll('\r', '').trim();
      if (line.isEmpty) continue;
      if (line.startsWith('#EXTM3U')) {
        final attrs = _attributes(line.substring('#EXTM3U'.length));
        for (final key in ['url-tvg', 'x-tvg-url']) {
          final value = attrs[key];
          if (value == null) continue;
          for (final part in value.split(RegExp('[,;]'))) {
            final url = _resolve(part.trim(), base);
            if (url != null && !epgUrls.contains(url)) epgUrls.add(url);
          }
        }
      } else if (line.startsWith('#EXTINF')) {
        final rest = line.substring('#EXTINF'.length);
        final comma = _nameComma(rest);
        pendingAttrs = _attributes(comma < 0 ? rest : rest.substring(0, comma));
        pendingName = comma < 0 ? null : rest.substring(comma + 1);
        pendingGroup = null;
      } else if (line.startsWith('#EXTGRP:')) {
        pendingGroup = line.substring('#EXTGRP:'.length).trim();
      } else if (line.startsWith('#')) {
        // Unknown tag (#EXTVLCOPT, #KODIPROP, comments): out of scope,
        // ignored without dropping the pending entry.
        continue;
      } else if (_looksLikeUrl(line, pending: pendingName != null)) {
        addEntry(line);
        pendingAttrs = null;
        pendingName = null;
        pendingGroup = null;
      }
      // Anything else is a broken line: skipped, list survives.
    }
    return M3uPlaylist(entries: entries, epgUrls: epgUrls);
  }

  /// Entries in playlist order.
  final List<M3uEntry> entries;

  /// Guide URLs declared in the header, in declared order.
  final List<String> epgUrls;

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  static List<String> _groups(String? groupTitle, String? extGroup) {
    final groups = <String>[];
    for (final part in (groupTitle ?? '').split(';')) {
      final group = part.trim();
      if (group.isNotEmpty && !groups.contains(group)) groups.add(group);
    }
    final extra = extGroup?.trim();
    if (extra != null && extra.isNotEmpty && !groups.contains(extra)) {
      groups.add(extra);
    }
    return groups;
  }

  static bool _looksLikeUrl(String line, {required bool pending}) {
    if (line.contains(' ') || line.startsWith('<')) return false;
    if (line.contains('://') || line.startsWith('//')) return true;
    // A relative path only counts as the URL of a pending entry, so
    // an HTML error page never becomes a channel.
    return pending && line.contains('/');
  }

  /// Resolves [raw] against [base]; null when not http/https.
  static String? _resolve(String raw, Uri? base) {
    if (raw.isEmpty) return null;
    final uri = base == null ? Uri.tryParse(raw) : base.resolve(raw);
    if (uri == null) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    if (uri.host.isEmpty) return null;
    return uri.toString();
  }

  static String? _resolveLogo(String? raw, Uri? base) {
    final logo = _clean(raw);
    if (logo == null) return null;
    return _resolve(logo, base) ?? logo;
  }

  static String _nameFromUrl(String url) {
    final segments = Uri.parse(url).pathSegments;
    final last = segments.isEmpty ? '' : segments.last;
    final name = last.replaceAll(RegExp(r'\.[a-zA-Z0-9]{2,5}$'), '').trim();
    return name.isEmpty ? 'Canal' : name;
  }

  /// Index of the comma that starts the display name: the first one
  /// outside quotes, after the duration/attributes block.
  static int _nameComma(String rest) {
    var inQuotes = false;
    for (var i = 0; i < rest.length; i++) {
      final char = rest[i];
      if (char == '"') inQuotes = !inQuotes;
      if (char == ',' && !inQuotes) return i;
    }
    return -1;
  }

  static final _attribute = RegExp(
    r'''([A-Za-z0-9_-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s,]+))''',
  );

  static Map<String, String> _attributes(String text) => {
    for (final match in _attribute.allMatches(text))
      match.group(1)!.toLowerCase():
          match.group(2) ?? match.group(3) ?? match.group(4) ?? '',
  };
}
