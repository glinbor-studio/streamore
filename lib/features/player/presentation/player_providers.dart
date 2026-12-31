import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/programme_reminder.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/data/prefs_video_fit_repository.dart';
import 'package:streamora/features/player/domain/media_sources.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/domain/progress_repository.dart';
import 'package:streamora/features/player/domain/resume_policy.dart';
import 'package:streamora/features/player/domain/video_fit.dart';

/// Where watching progress is stored. Override in tests.
final progressRepositoryProvider = Provider<ProgressRepository>(
  (ref) => PrefsProgressRepository(),
);

/// Entries for the "Continue watching" row, most recent first.
final continueWatchingProvider = FutureProvider<List<WatchProgress>>((
  ref,
) async {
  final all = await ref.watch(progressRepositoryProvider).all();
  return all.where(ResumePolicy.isContinuable).toList();
});

/// Where the video fit preference is stored. Override in tests.
final videoFitRepositoryProvider = Provider<PrefsVideoFitRepository>(
  (ref) => PrefsVideoFitRepository(),
);

/// Finds the downloaded file of a movie or episode. Override in the app.
///
/// The player does not know the downloads feature; the app layer connects
/// them. By default nothing is downloaded.
final localFileLookupProvider = Provider<LocalFileLookup>(
  (ref) =>
      (_) async => null,
);

/// Builds the download button for the item being played.
typedef DownloadButtonBuilder = Widget Function(PlaybackTarget target);

/// The download button shown in the player controls. Override in the app.
///
/// The player does not know the downloads feature; the app layer connects
/// them. With no builder the controls have no download button.
final downloadButtonBuilderProvider = Provider<DownloadButtonBuilder?>(
  (ref) => null,
);

/// Pending programme reminders. Override in the app.
///
/// The player does not know how the catalog keeps them; the app layer
/// connects them. By default there are none.
final playerRemindersProvider = Provider<List<ProgrammeReminder>>(
  (ref) => const [],
);

/// Adds a reminder of a programme of the channel, or removes the existing
/// one. Returns the text that says when the notice comes, if it was added.
typedef ReminderToggle = Future<String?> Function(
  BuildContext context,
  PlaybackTarget channel,
  EpgProgramme programme,
  ProgrammeReminder? existing,
);

/// What a programme of the player guide does when picked. Override in the
/// app; with none the guide is only for reading.
final reminderToggleProvider = Provider<ReminderToggle?>((ref) => null);

/// The saved video fit preference.
final videoFitProvider = FutureProvider<VideoFitMode>(
  (ref) => ref.watch(videoFitRepositoryProvider).get(),
);
