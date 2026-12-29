import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamora/features/player/domain/video_fit.dart';

/// Reads the stored value, or null when nothing is saved.
typedef VideoFitReader = Future<String?> Function();

/// Writes the stored value.
typedef VideoFitWriter = Future<void> Function(String value);

/// Preferences key of the stored blob.
const videoFitPrefsKey = 'video_fit_v1';

Future<String?> _readFit() =>
    SharedPreferencesAsync().getString(videoFitPrefsKey);

Future<void> _writeFit(String value) =>
    SharedPreferencesAsync().setString(videoFitPrefsKey, value);

/// Stores the user's preferred video fit in local app preferences.
///
/// Unknown or missing values fall back to [VideoFitMode.fill], so episodes
/// fill the screen by default.
class PrefsVideoFitRepository {
  /// Creates the repository with injectable reader and writer for tests.
  new({VideoFitReader reader = _readFit, VideoFitWriter writer = _writeFit})
    : _read = reader,
      _write = writer;

  final VideoFitReader _read;
  final VideoFitWriter _write;

  /// Returns the saved preference, or [VideoFitMode.fill] by default.
  Future<VideoFitMode> get() async {
    final raw = await _read();
    return raw == 'fit' ? VideoFitMode.fit : VideoFitMode.fill;
  }

  /// Saves [mode].
  Future<void> save(VideoFitMode mode) => _write(mode.name);
}
