import 'package:streamora/features/catalog/domain/epg.dart';

/// Parses an XMLTV guide into an [EpgGuide], pruning programmes far
/// from [now] (the feed can carry days of listings), like the Xtream
/// guide mapping. Broken rows are dropped; a guide that does not
/// parse at all yields an empty guide, never an error.
EpgGuide parseXmltv(String text, {DateTime? now}) =>
    EpgGuide(parseXmltvProgrammes(text, now: now));

/// Programmes of an XMLTV guide grouped by channel id, pruned like
/// [parseXmltv]. Lets several guides merge before indexing.
Map<String, List<EpgProgramme>> parseXmltvProgrammes(
  String text, {
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  final from = at.subtract(const Duration(hours: 6));
  final until = at.add(const Duration(hours: 48));
  final byChannelId = <String, List<EpgProgramme>>{};

  for (final match in _programme.allMatches(text)) {
    final attrs = _attributes(match.group(1)!);
    final channelId = attrs['channel']?.trim();
    final start = _instant(attrs['start']);
    final end = _instant(attrs['stop']);
    if (channelId == null || channelId.isEmpty) continue;
    if (start == null || end == null || !end.isAfter(start)) continue;
    if (!end.isAfter(from) || start.isAfter(until)) continue;
    final body = match.group(2)!;
    final title = _childText(body, 'title');
    if (title == null || title.isEmpty) continue;
    (byChannelId[channelId] ??= []).add(
      EpgProgramme(
        channelId: channelId,
        title: title,
        start: start,
        end: end,
        description: _childText(body, 'desc'),
      ),
    );
  }
  return byChannelId;
}

final _programme = RegExp(
  r'<programme\b([^>]*)>(.*?)</programme>',
  dotAll: true,
);

final _attribute = RegExp(r'''([\w-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')''');

Map<String, String> _attributes(String text) => {
  for (final match in _attribute.allMatches(text))
    match.group(1)!.toLowerCase(): match.group(2) ?? match.group(3) ?? '',
};

String? _childText(String body, String tag) {
  final match = RegExp(
    '<$tag\\b[^>]*>(.*?)</$tag>',
    dotAll: true,
  ).firstMatch(body);
  if (match == null) return null;
  final text = _decodeEntities(match.group(1)!).trim();
  return text.isEmpty ? null : text;
}

String _decodeEntities(String text) {
  final result = text.replaceAllMapped(
    RegExp(r'<!\[CDATA\[(.*?)\]\]>', dotAll: true),
    (match) => match.group(1)!,
  );
  return result
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAllMapped(RegExp(r'&#(\d+);'), (match) {
        final code = int.tryParse(match.group(1)!);
        return code == null ? match.group(0)! : String.fromCharCode(code);
      })
      .replaceAll('&amp;', '&');
}

/// XMLTV instant: `yyyyMMddHHmmss` plus an optional `±zzzz` offset.
/// Without an offset the time is read as UTC, as providers emit it.
DateTime? _instant(String? raw) {
  final text = raw?.trim();
  if (text == null) return null;
  final match = RegExp(
    r'^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})?\s*([+-]\d{4})?',
  ).firstMatch(text);
  if (match == null) return null;
  var instant = DateTime.utc(
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3)!),
    int.parse(match.group(4)!),
    int.parse(match.group(5)!),
    int.parse(match.group(6) ?? '0'),
  );
  final offset = match.group(7);
  if (offset != null) {
    final sign = offset.startsWith('-') ? -1 : 1;
    final hours = int.parse(offset.substring(1, 3));
    final minutes = int.parse(offset.substring(3, 5));
    instant = instant.subtract(
      Duration(hours: sign * hours, minutes: sign * minutes),
    );
  }
  return instant;
}
