import 'package:flutter/foundation.dart';
import 'package:streamora/features/player/domain/playback.dart';

/// Episode number parsed from a subtitle such as "S1 E3 · Title".
String? episodeNumber(PlaybackTarget target) {
  final sub = target.subtitle;
  if (sub == null) return null;
  return RegExp(r'E(\d+)').firstMatch(sub)?.group(1);
}

/// Episode title parsed from a subtitle such as "S1 E3 · Title".
String? episodeTitle(PlaybackTarget target) {
  final sub = target.subtitle;
  if (sub == null) return null;
  final parts = sub.split(' · ');
  if (parts.length < 2) return null;
  return parts.sublist(1).join(' · ').trim();
}

/// Top bar label: "Series · Ep. 3: Title" for numbered episodes, else
/// the title. The series goes first: the number and title alone did not
/// say which series was playing.
String episodeLabel(PlaybackTarget target) {
  final number = target.kind == PlaybackKind.episode
      ? episodeNumber(target)
      : null;
  if (number == null) return target.title;
  final title = episodeTitle(target);
  final episode = title == null || title.isEmpty
      ? 'Ep. $number'
      : 'Ep. $number: $title';
  return target.title.isEmpty ? episode : '${target.title} · $episode';
}

/// Texts the player controls show around the current episode.
///
/// Compared by value, so a [ValueNotifier] only notifies on real changes.
@immutable
class EpisodeLabels {
  /// Creates labels from already computed texts.
  const new({
    this.current,
    this.previous,
    this.next,
    bool? hasPrevious,
    bool? hasNext,
  }) : hasPrevious = hasPrevious ?? previous != null,
       hasNext = hasNext ?? next != null;

  /// Labels for [current] and its neighbours in the queue.
  factory of(
    PlaybackTarget current, {
    PlaybackTarget? previous,
    PlaybackTarget? next,
  }) => EpisodeLabels(
    current: episodeLabel(current),
    previous: previous == null ? null : episodeNumber(previous),
    next: next == null ? null : episodeNumber(next),
    hasPrevious: previous != null,
    hasNext: next != null,
  );

  /// Top bar label of what is being played.
  final String? current;

  /// Episode number of the previous episode.
  final String? previous;

  /// Episode number of the next episode.
  final String? next;

  /// Whether there is a previous episode, even without a known number.
  final bool hasPrevious;

  /// Whether there is a next episode, even without a known number.
  final bool hasNext;

  @override
  bool operator ==(Object other) =>
      other is EpisodeLabels &&
      other.current == current &&
      other.previous == previous &&
      other.next == next &&
      other.hasPrevious == hasPrevious &&
      other.hasNext == hasNext;

  @override
  int get hashCode =>
      Object.hash(current, previous, next, hasPrevious, hasNext);
}
