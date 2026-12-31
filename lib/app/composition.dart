import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/download_button.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/features/auth/data/secure_credential_store.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/auth_failure.dart';
import 'package:streamora/features/auth/domain/auth_repository.dart';
import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/data/file_catalog_snapshots.dart';
import 'package:streamora/features/catalog/data/m3u_catalog_repository.dart';
import 'package:streamora/features/catalog/data/m3u_playlist_loader.dart';
import 'package:streamora/features/catalog/data/tmdb_trending_source.dart';
import 'package:streamora/features/catalog/data/xtream_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/cached_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/catalog_repository.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/trending.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/programme_reminder_actions.dart';
import 'package:streamora/features/catalog/presentation/programme_reminders.dart';
import 'package:streamora/features/player/presentation/picture_in_picture.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';

/// Shares the playlist validated at sign-in with the first catalog load.
final m3uPlaylistHandoffProvider = Provider<M3uPlaylistHandoff>(
  (ref) => M3uPlaylistHandoff(),
);

/// Catalog lists kept on the device. Override in tests.
final catalogSnapshotsProvider = Provider<FileCatalogSnapshots>(
  (ref) => FileCatalogSnapshots(),
);

/// Builds the catalog repository that matches the current auth session.
///
/// Only Xtream catalogs are kept on the device: M3U entries carry
/// playback URLs, which can embed credentials.
CatalogRepository buildCatalogRepository(Ref ref) {
  final session = ref.watch(authControllerProvider).value;
  final repository = CachedCatalogRepository(
    switch (session) {
      XtreamSession(:final credentials) => XtreamCatalogRepository(credentials),
      M3uSession(:final source) => M3uCatalogRepository(
        playlistUrl: source.playlistUrl,
        epgUrl: source.epgUrl,
        loadPlaylist: ref.watch(m3uPlaylistHandoffProvider).load,
      ),
      DemoSession() => DemoCatalogRepository(),
      null => throw StateError('No active session'),
    },
    snapshots: switch (session) {
      XtreamSession(:final credentials) =>
        ref
            .watch(catalogSnapshotsProvider)
            .forAccount(
              hiddenLiveCategoriesAccountKey(
                server: credentials.server,
                username: credentials.username,
              ),
            ),
      _ => null,
    },
  );
  ref.onDispose(repository.dispose);
  return repository;
}

/// Whether the current session is an M3U playlist, for the catalog's
/// empty-section messages.
bool buildIsM3uCatalog(Ref ref) =>
    ref.watch(authControllerProvider).value is M3uSession;

/// TMDB API read access token, injected at build time from a CI secret
/// (`--dart-define=TMDB_READ_TOKEN=...`). Empty in local and CI builds
/// without it, which turns the "Tendencias" row off.
const tmdbReadToken = String.fromEnvironment('TMDB_READ_TOKEN');

/// Builds the trending source: TMDB for a provider session when the build has
/// a token, none otherwise (the Demo catalog has nothing to match).
TrendingSource? buildTrendingSource(Ref ref, {String token = tmdbReadToken}) {
  if (token.isEmpty) return null;
  final session = ref.watch(authControllerProvider).value;
  // Matching is by title, so an M3U catalog can use it too; the Demo
  // catalog has nothing to match.
  return session is XtreamSession || session is M3uSession
      ? TmdbTrendingSource(token: token)
      : null;
}

/// Account whose hidden live categories apply, from the session:
/// derived from server+username (no password) for a provider account,
/// the demo selection in Demo Mode. The selection itself is stored
/// per account and survives signing out.
String buildHiddenLiveCategoriesAccountKey(Ref ref) {
  final session = ref.watch(authControllerProvider).value;
  return switch (session) {
    XtreamSession(:final credentials) => hiddenLiveCategoriesAccountKey(
      server: credentials.server,
      username: credentials.username,
    ),
    M3uSession(:final source) => m3uHiddenLiveCategoriesAccountKey(
      source.playlistUrl,
    ),
    DemoSession() => demoHiddenLiveCategoriesAccountKey,
    null => 'signed-out',
  };
}

/// Auth repository with the real M3U validation: the playlist is
/// downloaded and parsed before a session is created, and loader
/// failures become typed auth failures without the URL. The validated
/// playlist is handed to the catalog so it is not downloaded twice.
AuthRepository buildAuthRepository(Ref ref) => XtreamAuthRepository(
  store: const SecureCredentialStore(),
  validateM3u: (source) async {
    try {
      await ref.read(m3uPlaylistHandoffProvider).validate(source.playlistUrl);
    } on M3uLoadFailure catch (failure) {
      throw AuthFailure(switch (failure.kind) {
        M3uLoadFailureKind.invalidUrl => AuthFailureType.invalidUrl,
        M3uLoadFailureKind.network => AuthFailureType.network,
        M3uLoadFailureKind.unauthorized => AuthFailureType.unauthorized,
        M3uLoadFailureKind.serverError => AuthFailureType.serverError,
        M3uLoadFailureKind.notPlaylist => AuthFailureType.invalidPlaylist,
        M3uLoadFailureKind.empty => AuthFailureType.emptyPlaylist,
        M3uLoadFailureKind.tooLarge => AuthFailureType.playlistTooLarge,
      });
    }
  },
);

/// Lets the guide of the player read and change the catalog reminders.
final List<Override> playerReminderOverrides = [
  playerRemindersProvider.overrideWith(
    (ref) => ref.watch(programmeRemindersProvider).value ?? const [],
  ),
  reminderToggleProvider.overrideWith(
    (ref) => (context, channel, programme, existing) async {
      final notifier = ref.read(programmeRemindersProvider.notifier);
      if (existing != null) {
        await notifier.remove(existing);
        return null;
      }
      final added = await addProgrammeReminder(
        context,
        notifier: notifier,
        alarms: ref.read(programmeReminderAlarmsProvider),
        channel: LiveChannel(id: channel.id, title: channel.title),
        programme: programme,
      );
      return added.message;
    },
  ),
];

/// Wires features together. This is the only place that knows several
/// features at once.
final List<Override> appOverrides = [
  authRepositoryProvider.overrideWith(buildAuthRepository),
  televisionProvider.overrideWith(
    (ref) => const PictureInPictureChannel().isTelevision(),
  ),
  catalogRepositoryProvider.overrideWith(buildCatalogRepository),
  isM3uCatalogProvider.overrideWith(buildIsM3uCatalog),
  hiddenLiveCategoriesAccountKeyProvider.overrideWith(
    buildHiddenLiveCategoriesAccountKey,
  ),
  trendingSourceProvider.overrideWith(buildTrendingSource),
  downloadButtonBuilderProvider.overrideWithValue((target) {
    final item = downloadItemOf(target);
    return item == null
        ? const SizedBox.shrink()
        : DownloadButton(item: item, compact: true);
  }),
  localFileLookupProvider.overrideWith(
    (ref) =>
        (key) => ref.read(downloadManagerProvider).localPath(key),
  ),
  ...playerReminderOverrides,
];
