import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// Room a detail page needs below its backdrop for the title and the actions.
const double _detailActionsRoom = 320;

/// Height of the backdrop of a detail page: [full], or less on a short screen
/// such as a television, so the play button is always in sight.
double detailBackdropHeight(BuildContext context, double full) =>
    (MediaQuery.sizeOf(context).height - _detailActionsRoom).clamp(120.0, full);

/// Back arrow of a detail page, drawn on a scrim so it stays readable over a
/// bright backdrop, with a 48 px touch target.
class DetailBackButton extends StatelessWidget {
  /// Creates the button.
  const new({super.key});

  @override
  Widget build(BuildContext context) => SizedBox.square(
    key: const Key('detail-back'),
    dimension: 48,
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: IconButton.filled(
        style: IconButton.styleFrom(
          backgroundColor: Colors.black.withValues(alpha: 0.5),
          foregroundColor: AppColors.text,
        ),
        tooltip: 'Volver',
        icon: const Icon(Icons.arrow_back),
        onPressed: () => Navigator.of(context).pop(),
      ),
    ),
  );
}

/// Name of the movie or series on its detail page, the largest text there.
class DetailTitle extends StatelessWidget {
  /// Creates the title.
  const new(this.title, {super.key});

  /// Text shown.
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final isWide = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    return Text(
      title,
      style: (isWide ? theme.displayMedium : theme.headlineLarge)?.copyWith(
        fontWeight: FontWeight.w800,
        height: 1.1,
        letterSpacing: -0.5,
      ),
    );
  }
}

/// Keeps running text at a readable line length on wide windows.
///
/// Lines much longer than ~100 characters are tiring to read, so on desktop the
/// synopsis wraps at [maxWidth] instead of stretching across the window.
class ReadableText extends StatelessWidget {
  /// Wraps [child] so it is never wider than [maxWidth].
  const new({required this.child, this.maxWidth = 760, super.key});

  /// The text block.
  final Widget child;

  /// Widest the text may be.
  final double maxWidth;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: maxWidth),
    child: child,
  );
}

/// Genres as a wrapping row of chips.
class GenreChips extends StatelessWidget {
  /// Creates the chips for [genres].
  const new({required this.genres, super.key});

  /// Individual genre names.
  final List<String> genres;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final genre in genres)
        Chip(
          label: Text(genre),
          visualDensity: VisualDensity.compact,
          backgroundColor: AppColors.surfaceHigh,
          side: BorderSide.none,
        ),
    ],
  );
}
