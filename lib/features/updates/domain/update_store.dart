import 'package:streamora/features/updates/domain/app_version.dart';
import 'package:streamora/features/updates/domain/update_release.dart';

/// What the update check remembers between app openings: when it
/// last asked GitHub, what it answered and which version the user
/// silenced with No. Later remembers nothing on purpose.
class StoredUpdateState {
  /// Creates stored state; everything starts empty.
  const new({this.lastCheckAt, this.cachedRelease, this.dismissedVersion});

  /// Reads stored state from its JSON form.
  factory fromJson(Map<String, dynamic> json) => StoredUpdateState(
    lastCheckAt: DateTime.tryParse(json['lastCheckAt'] as String? ?? ''),
    cachedRelease: switch (json['cachedRelease']) {
      final Map<String, dynamic> release => UpdateRelease.fromJson(release),
      _ => null,
    },
    dismissedVersion: AppVersion.tryParse(
      json['dismissedVersion'] as String? ?? '',
    ),
  );

  /// When GitHub was last asked, for the daily cache.
  final DateTime? lastCheckAt;

  /// Last release GitHub answered, served from cache meanwhile.
  final UpdateRelease? cachedRelease;

  /// Version silenced with No, if any.
  final AppVersion? dismissedVersion;

  /// Whether the cached answer is still fresh at [now]: the check
  /// asks GitHub at most once a day.
  bool isFreshAt(DateTime now) {
    final checked = lastCheckAt;
    if (checked == null) return false;
    return now.difference(checked) < const Duration(days: 1);
  }

  /// A copy with the given fields replaced.
  StoredUpdateState copyWith({
    DateTime? lastCheckAt,
    UpdateRelease? cachedRelease,
    AppVersion? dismissedVersion,
  }) => StoredUpdateState(
    lastCheckAt: lastCheckAt ?? this.lastCheckAt,
    cachedRelease: cachedRelease ?? this.cachedRelease,
    dismissedVersion: dismissedVersion ?? this.dismissedVersion,
  );

  /// JSON form for local storage.
  Map<String, dynamic> toJson() => {
    'lastCheckAt': lastCheckAt?.toIso8601String(),
    'cachedRelease': cachedRelease?.toJson(),
    'dismissedVersion': dismissedVersion?.toString(),
  };
}

/// Local storage for [StoredUpdateState].
abstract interface class UpdateStore {
  /// Loads the stored state, empty when there is none.
  Future<StoredUpdateState> load();

  /// Saves [state], replacing what was stored.
  Future<void> save(StoredUpdateState state);
}
