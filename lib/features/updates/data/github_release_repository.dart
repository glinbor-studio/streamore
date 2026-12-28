import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:streamora/features/updates/domain/app_version.dart';
import 'package:streamora/features/updates/domain/update_release.dart';
import 'package:streamora/features/updates/domain/update_repository.dart';

/// [LatestReleaseRepository] against the public GitHub API.
///
/// No token and no user or account data: it only asks for the
/// latest stable release of the public repository, at most once
/// a day thanks to the caller's cache.
class GitHubReleaseRepository implements LatestReleaseRepository {
  /// Creates the repository. [client] is injectable for tests.
  new({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static final Uri _latestUri = Uri.parse(
    'https://api.github.com/repos/glinbor-studio/streamore'
    '/releases/latest',
  );

  @override
  Future<UpdateRelease?> fetchLatest() async {
    final response = await _client.get(
      _latestUri,
      headers: const {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'Streamore',
      },
    );
    if (response.statusCode != 200) {
      throw HttpException(
        'GitHub answered ${response.statusCode} for the latest release',
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return null;
    if (decoded['draft'] == true || decoded['prerelease'] == true) {
      return null;
    }
    final version = AppVersion.tryParse(decoded['tag_name'] as String? ?? '');
    if (version == null) return null;
    final rawAssets = decoded['assets'];
    return UpdateRelease(
      version: version,
      notes: decoded['body'] as String? ?? '',
      assets: [
        if (rawAssets is List)
          for (final asset in rawAssets)
            if (asset is Map<String, dynamic>)
              ReleaseAsset(
                name: asset['name'] as String? ?? '',
                downloadUrl: asset['browser_download_url'] as String? ?? '',
              ),
      ],
    );
  }
}
