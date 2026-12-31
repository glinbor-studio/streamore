import 'package:meta/meta.dart';

/// A stable release version, like `0.11.0` from the `v0.11.0` tag.
///
/// Prereleases do not parse: the update check only ever compares
/// stable releases, so a beta tag is treated as no version at all.
@immutable
class AppVersion implements Comparable<AppVersion> {
  /// Creates a version from its three numeric parts.
  const new(this.major, this.minor, this.patch);

  /// Parses `v0.11.0`, `0.11.0`, `1.2` or `1.0.0+3`; null for
  /// prereleases and anything that is not a plain version.
  static AppVersion? tryParse(String raw) {
    var text = raw.trim();
    if (text.startsWith('v') || text.startsWith('V')) {
      text = text.substring(1);
    }
    text = text.split('+').first;
    if (text.contains('-')) return null;
    final parts = text.split('.');
    if (parts.isEmpty || parts.length > 3) return null;
    final numbers = <int>[];
    for (final part in parts) {
      final number = int.tryParse(part);
      if (number == null || number < 0) return null;
      numbers.add(number);
    }
    while (numbers.length < 3) {
      numbers.add(0);
    }
    return AppVersion(numbers[0], numbers[1], numbers[2]);
  }

  /// First number of the version.
  final int major;

  /// Second number of the version.
  final int minor;

  /// Third number of the version.
  final int patch;

  /// The version as users see it, like `v0.11.0`.
  String get label => 'v$this';

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  /// Whether this version is older than [other].
  bool operator <(AppVersion other) => compareTo(other) < 0;

  /// Whether this version is newer than [other].
  bool operator >(AppVersion other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      major == other.major &&
      minor == other.minor &&
      patch == other.patch;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}

/// Where this build was distributed from, baked in at build time.
///
/// Only [github] builds check for updates: each store updates its
/// own builds and pull request test builds must never prompt.
enum UpdateChannel {
  /// APK or Windows setup downloaded from GitHub Releases.
  github,

  /// Microsoft Store package, updated by the Store itself.
  store,

  /// Amazon Appstore package for Fire TV, updated by that store.
  amazon,

  /// Pull request test build or local development build.
  test;

  /// Parses the `STREAMORE_CHANNEL` build define; anything unknown
  /// is [test], so a build without defines never prompts.
  static UpdateChannel parse(String raw) => switch (raw.trim()) {
    'github' => UpdateChannel.github,
    'store' => UpdateChannel.store,
    'amazon' => UpdateChannel.amazon,
    _ => UpdateChannel.test,
  };
}

/// Version and channel of this build, from build-time defines.
///
/// The release workflow passes the tag version and the channel;
/// local and CI builds pass nothing and stay silent.
class BuildInfo {
  /// Creates build info; [version] is null when unknown.
  const new({required this.version, required this.channel});

  /// Reads `STREAMORE_VERSION` and `STREAMORE_CHANNEL` defines.
  factory fromEnvironment() => BuildInfo(
    version: AppVersion.tryParse(
      const String.fromEnvironment('STREAMORE_VERSION'),
    ),
    channel: UpdateChannel.parse(
      const String.fromEnvironment('STREAMORE_CHANNEL'),
    ),
  );

  /// Installed version, when the build recorded one.
  final AppVersion? version;

  /// Distribution channel of this build.
  final UpdateChannel channel;

  /// Whether this build may check for updates at all.
  bool get canCheck => channel == UpdateChannel.github && version != null;
}
