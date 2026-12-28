import 'package:streamora/features/updates/domain/app_version.dart';

/// One downloadable file of a GitHub release.
class ReleaseAsset {
  /// Creates an asset.
  const new({required this.name, required this.downloadUrl});

  /// Reads an asset from its cached JSON form.
  factory fromJson(Map<String, dynamic> json) => ReleaseAsset(
    name: json['name'] as String? ?? '',
    downloadUrl: json['url'] as String? ?? '',
  );

  /// File name, like `streamore-android-v0.11.0.apk`.
  final String name;

  /// Public download URL of the file.
  final String downloadUrl;

  /// Cached JSON form.
  Map<String, dynamic> toJson() => {'name': name, 'url': downloadUrl};
}

/// What kind of device would install an update, which decides
/// which release asset it downloads.
enum UpdateTarget {
  /// Modern Android phone (arm64).
  androidArm64,

  /// Old 32-bit Android phone (armv7).
  androidLegacy,

  /// Windows desktop.
  windows,

  /// Android TV / Fire TV: shows the Downloader code instead.
  television,

  /// Anything else: no matching download.
  unsupported,
}

/// The latest stable release published on GitHub.
class UpdateRelease {
  /// Creates a release.
  const new({required this.version, required this.notes, required this.assets});

  /// Reads a release from its cached JSON form; null when the
  /// cached version does not parse.
  static UpdateRelease? fromJson(Map<String, dynamic> json) {
    final version = AppVersion.tryParse(json['version'] as String? ?? '');
    if (version == null) return null;
    final rawAssets = json['assets'];
    return UpdateRelease(
      version: version,
      notes: json['notes'] as String? ?? '',
      assets: [
        if (rawAssets is List)
          for (final asset in rawAssets)
            if (asset is Map<String, dynamic>) ReleaseAsset.fromJson(asset),
      ],
    );
  }

  /// Release version, from its tag.
  final AppVersion version;

  /// Release notes as published (markdown, Spanish).
  final String notes;

  /// Downloadable files of the release.
  final List<ReleaseAsset> assets;

  /// The asset [target] should download, or null when the release
  /// has none for it (television uses the Downloader code).
  ReleaseAsset? assetFor(UpdateTarget target) {
    final wanted = switch (target) {
      UpdateTarget.androidArm64 => 'streamore-android-v$version.apk',
      UpdateTarget.androidLegacy => 'streamore-android-legacy-v$version.apk',
      UpdateTarget.windows => 'streamore-windows-v$version-setup.exe',
      UpdateTarget.television || UpdateTarget.unsupported => null,
    };
    if (wanted == null) return null;
    for (final asset in assets) {
      if (asset.name == wanted) return asset;
    }
    return null;
  }

  /// Cached JSON form.
  Map<String, dynamic> toJson() => {
    'version': version.toString(),
    'notes': notes,
    'assets': [for (final asset in assets) asset.toJson()],
  };
}

/// Whether [latest] is newer than the installed version. This is
/// what the pending dot follows, even after saying No.
bool hasPendingUpdate({
  required AppVersion? installed,
  required UpdateRelease? latest,
}) => installed != null && latest != null && latest.version > installed;

/// Whether the notice dialog should show on this app opening.
///
/// Later stores nothing, so the next opening prompts again; No
/// stores [dismissedVersion] and only a still newer release
/// prompts after that.
bool shouldShowUpdateNotice({
  required UpdateChannel channel,
  required AppVersion? installed,
  required UpdateRelease? latest,
  required AppVersion? dismissedVersion,
}) {
  if (channel != UpdateChannel.github) return false;
  if (!hasPendingUpdate(installed: installed, latest: latest)) {
    return false;
  }
  return dismissedVersion == null || latest!.version > dismissedVersion;
}

/// Turns published release notes into plain text for the dialog:
/// drops the downloads guide the workflow prepends and strips
/// markdown marks, keeping the "what is new" lines.
String cleanReleaseNotes(String body) {
  final kept = <String>[];
  var skippingDownloads = false;
  for (final rawLine in body.split('\n')) {
    final line = rawLine.trimRight();
    final heading = RegExp(r'^#{1,6}\s+(.*)$').firstMatch(line.trim());
    if (heading != null) {
      final title = heading.group(1)!.trim().toLowerCase();
      skippingDownloads = title == 'descargas' || title == 'downloads';
      // The "Novedades" heading adds nothing under the dialog
      // title; other headings stay as plain lines.
      if (skippingDownloads || title == 'novedades') continue;
      kept.add(heading.group(1)!.trim());
      continue;
    }
    if (skippingDownloads) continue;
    var text = line.trim();
    if (text == '---' || text == '***') continue;
    text = text
        .replaceAllMapped(
          RegExp(r'!\[([^\]]*)\]\([^)]*\)'),
          (match) => match.group(1) ?? '',
        )
        .replaceAllMapped(
          RegExp(r'\[([^\]]+)\]\([^)]*\)'),
          (match) => match.group(1) ?? '',
        )
        .replaceAll('**', '')
        .replaceAll('__', '')
        .replaceAll('`', '')
        .replaceFirst(RegExp(r'^>\s?'), '');
    kept.add(text);
  }
  return kept.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}
