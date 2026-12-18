import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/shared/text_normalizer.dart';

final _sportsWords = RegExp(
  r'\b(deportes?|sports?|futbol|football|soccer|liga|laliga|champions|dazn|'
  'f1|formula ?1|motor|motogp|nba|baloncesto|basket|tenis|tennis|golf|'
  r'ufc|boxeo|eurosport|espn)\b',
);

/// True when [name] looks like a sports category.
bool isSportsCategory(String name) =>
    _sportsWords.hasMatch(TextNormalizer.normalize(name));

/// [categories] with sports ones first, keeping the provider's order
/// within each part. Live sports is what people zap to most.
List<MediaCategory> sportsFirst(List<MediaCategory> categories) => [
  for (final c in categories)
    if (isSportsCategory(c.name)) c,
  for (final c in categories)
    if (!isSportsCategory(c.name)) c,
];
