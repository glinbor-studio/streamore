import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';

/// Card at the top of the player that explains a playback error.
///
/// It sits over the video instead of covering it, so a stream that recovers
/// stays visible behind it, and it always offers a way out.
class PlaybackErrorBanner extends StatelessWidget {
  /// Creates the banner.
  const new({
    required this.message,
    required this.onRetry,
    required this.onBack,
    super.key,
  });

  /// Plain-language cause of the error.
  final String message;

  /// Called when the user asks to try again.
  final VoidCallback onRetry;

  /// Called when the user wants to leave the player.
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        // Below the back button that the player keeps in the top-left corner.
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 64, 16, 0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Material(
              key: const Key('playback-error-card'),
              color: AppColors.surfaceHigh.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(AppRadii.medium),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.cloud_off, color: AppColors.textMuted),
                        const SizedBox(width: 12),
                        Expanded(child: Text(message)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        TextButton(
                          clipBehavior: Clip.none,
                          key: const Key('playback-error-back'),
                          onPressed: onBack,
                          child: const Text('Volver'),
                        ),
                        FilledButton(
                          key: const Key('playback-error-retry'),
                          onPressed: onRetry,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
