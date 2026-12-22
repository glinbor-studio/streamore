import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/shared/theme/app_theme.dart';

/// Programme running on the watched channel and the instant the
/// controls paint against, so the progress moves without refetching.
typedef LiveGuideState = ({EpgProgramme current, DateTime now});

/// "EN DIRECTO" mark for the live TV controls.
///
/// Live streams have no timeline, so this replaces the seek bar and the
/// elapsed time that make sense only for movies and episodes.
class LiveBadge extends StatelessWidget {
  /// Creates the badge.
  const new({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          key: Key('live-badge-dot'),
          decoration: BoxDecoration(
            color: AppColors.live,
            shape: BoxShape.circle,
          ),
          child: SizedBox.square(dimension: 8),
        ),
        SizedBox(width: 8),
        Text(
          'EN DIRECTO',
          style: TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
      ],
    ),
  );
}

/// «Ahora: programa · hasta HH:MM» next to the EN DIRECTO badge, with
/// the elapsed fraction as a thin progress bar under it when the bar
/// has room; in a narrow bar the text alone stays.
class LiveNowLine extends StatelessWidget {
  /// Creates the line for [programme] painted against [now].
  const new({required this.programme, required this.now, super.key});

  /// Programme running now.
  final EpgProgramme programme;

  /// Instant the progress is painted against.
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Under this width the bar would be a stub next to the track
        // buttons; the text already says when the programme ends.
        final showProgress = constraints.maxWidth >= 160;
        return Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              programme.nowLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 12.5),
            ),
            if (showProgress) ...[
              const SizedBox(height: 4),
              LinearProgressIndicator(
                key: const Key('live-now-progress'),
                value: programme.progressAt(now),
                minHeight: 3,
                borderRadius: BorderRadius.circular(2),
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation(AppColors.accent),
              ),
            ],
          ],
        );
      },
    );
  }
}
