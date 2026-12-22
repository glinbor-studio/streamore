import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

const double _dialogMaxWidth = 480;

/// Opens [builder] on a surface that fits the platform.
///
/// Phones get a bottom sheet with a drag handle. On Windows a sheet pinned to
/// the bottom of a wide window looks like a stretched phone screen, so the same
/// content opens as a centred dialog instead. The content closes itself with
/// `Navigator.pop` on the context it receives, in both cases.
Future<void> showAdaptiveSheet(
  BuildContext context, {
  required WidgetBuilder builder,
  double maxWidth = 640,
  double maxHeightFactor = 0.9,
}) {
  final maxHeight = MediaQuery.sizeOf(context).height * maxHeightFactor;
  if (defaultTargetPlatform == TargetPlatform.windows) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: _dialogMaxWidth,
            maxHeight: maxHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: 20),
            child: builder(dialogContext),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
    builder: builder,
  );
}
