import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';

/// Opens [builder] as a panel docked to the right edge, full height.
///
/// On a landscape phone a bottom sheet leaves a short strip of list under the
/// video; the panel keeps the video visible on the left and gives the list the
/// whole height. It closes with `Navigator.pop` on the context it receives, or
/// by tapping outside.
Future<void> showSidePanel(
  BuildContext context, {
  required WidgetBuilder builder,
  double maxWidth = 420,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  barrierColor: Colors.black54,
  transitionDuration: const Duration(milliseconds: 220),
  pageBuilder: (panelContext, _, _) {
    final width = math.min(maxWidth, MediaQuery.sizeOf(panelContext).width / 2);
    return Align(
      alignment: Alignment.centerRight,
      child: Material(
        key: const Key('side-panel'),
        color: AppColors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.horizontal(
            left: Radius.circular(AppRadii.large),
          ),
          side: BorderSide(color: AppColors.text.withValues(alpha: 0.08)),
        ),
        child: SizedBox(
          width: width,
          height: double.infinity,
          // Only the top and bottom insets: the panel itself sits at the edge,
          // so the rows and their highlight can reach it.
          child: SafeArea(
            left: false,
            right: false,
            child: Padding(
              padding: const EdgeInsets.only(top: 20),
              child: builder(panelContext),
            ),
          ),
        ),
      ),
    );
  },
  transitionBuilder: (_, animation, _, child) => SlideTransition(
    position: Tween<Offset>(
      begin: const Offset(1, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
    child: child,
  ),
);
