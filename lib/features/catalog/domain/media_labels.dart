/// Readable duration for a provider value such as "00:27:00".
///
/// Clock values become "27 min" or "1 h 30 min"; anything else is kept, and
/// blank values become null.
String? durationLabel(String? raw) {
  final value = raw?.trim();
  if (value == null || value.isEmpty) return null;
  final match = RegExp(r'^(\d+):(\d{2}):(\d{2})$').firstMatch(value);
  if (match == null) return value;
  final hours = int.parse(match.group(1)!);
  final minutes = int.parse(match.group(2)!);
  final seconds = int.parse(match.group(3)!);
  final total = hours * 60 + minutes + (seconds >= 30 ? 1 : 0);
  if (total < 60) return '$total min';
  final h = total ~/ 60;
  final m = total % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

/// Comma separated list with a single space after each comma.
String? spacedList(String? raw) {
  final items = raw
      ?.split(',')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty);
  if (items == null || items.isEmpty) return null;
  return items.join(', ');
}

/// Spanish names of the English genres providers copy from TMDB.
const _spanishGenres = {
  'action': 'Acción',
  'action & adventure': 'Acción y aventura',
  'adventure': 'Aventura',
  'animation': 'Animación',
  'comedy': 'Comedia',
  'crime': 'Crimen',
  'documentary': 'Documental',
  'drama': 'Drama',
  'family': 'Familia',
  'fantasy': 'Fantasía',
  'history': 'Historia',
  'horror': 'Terror',
  'kids': 'Infantil',
  'music': 'Música',
  'mystery': 'Misterio',
  'news': 'Noticias',
  'reality': 'Reality',
  'romance': 'Romance',
  'sci-fi': 'Ciencia ficción',
  'sci-fi & fantasy': 'Ciencia ficción y fantasía',
  'science fiction': 'Ciencia ficción',
  'soap': 'Telenovela',
  'talk': 'Entrevistas',
  'thriller': 'Suspense',
  'tv movie': 'Película de TV',
  'war': 'Bélica',
  'war & politics': 'Bélica y política',
  'western': 'Western',
};

/// Individual genres of a label such as "Animación / Familia, Comedia".
///
/// The usual English genres come out in Spanish, and a genre given in
/// both languages shows once. Any other genre is kept as it comes.
List<String> genreList(String? raw) {
  final genres = <String>[];
  for (final part in (raw ?? '').split(RegExp('[/,]'))) {
    final genre = part.trim();
    if (genre.isEmpty) continue;
    final name = _spanishGenres[genre.toLowerCase()] ?? genre;
    if (!genres.contains(name)) genres.add(name);
  }
  return genres;
}

/// Episode title without the series name and the SxxExx code that some
/// providers put in front ("Trinity (2026) S01E01 - Title" becomes "Title").
String cleanEpisodeTitle(String title) {
  final match = RegExp(r'^.*?\bS\d{1,2}E\d{1,3}\s*[-–:]\s*(.+)$')
      .firstMatch(title.trim());
  return match?.group(1)?.trim() ?? title;
}
