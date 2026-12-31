import 'package:material_ui/material_ui.dart';

/// Height reserved above and below a skip button for its episode label.
const double skipLabelHeight = 16;

/// A previous/next episode button with its label above.
///
/// The same space is kept below, so the button sits at the vertical centre of
/// the slot and stays level with the play button next to it.
class SkipButtonSlot extends StatelessWidget {
  /// Creates a slot around [button] with [label] above it.
  const new({
    required this.button,
    required this.label,
    this.visible = true,
    super.key,
  });

  /// The skip button.
  final Widget button;

  /// Label shown above the button (may be empty).
  final Widget label;

  /// False when there is nowhere to skip to. The space stays, so the play
  /// button does not move.
  final bool visible;

  @override
  Widget build(BuildContext context) => Visibility(
    visible: visible,
    maintainSize: true,
    maintainAnimation: true,
    maintainState: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: skipLabelHeight, child: label),
        button,
        const SizedBox(height: skipLabelHeight),
      ],
    ),
  );
}
