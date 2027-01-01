import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';

/// Fraction watched for each unfinished movie or episode key, e.g.
/// `episode:9001` or `movie:7`.
///
/// Lives in the app layer so catalog widgets can show a "watching" state
/// without importing the player UI directly. Built on the "Seguir viendo"
/// list, so it refreshes when the player saves progress on leaving.
final episodeProgressProvider = FutureProvider<Map<String, double>>((
  ref,
) async {
  final entries = await ref.watch(continueWatchingProvider.future);
  return <String, double>{
    for (final p in entries)
      p.key: (p.durationMs > 0 ? p.positionMs / p.durationMs : 0.0).clamp(
        0.0,
        1.0,
      ),
  };
});
