import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/nav.dart';

/// Frosted glass behind a pinned header: what scrolls under it shows
/// through, blurred, instead of being cut off by a solid band.
class GlassHeader extends StatelessWidget {
  /// Creates the header.
  const new({required this.child, super.key});

  /// Header content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final content = ColoredBox(
      color: AppColors.background.withValues(alpha: enableNavBlur ? 0.6 : 0.94),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppColors.text.withValues(alpha: 0.06)),
          ),
        ),
        child: child,
      ),
    );
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: content,
      ),
    );
  }
}
