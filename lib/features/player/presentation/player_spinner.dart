import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The only loading spinner over the video, white like the buttons.
///
/// It stays the same widget from the opening of the player to the end of the
/// buffering, so the wait never looks like it starts twice.
class PlayerSpinner extends StatelessWidget {
  /// Creates the spinner.
  const new({required this.starting, required this.buffering, super.key});

  /// True until the first picture.
  final ValueListenable<bool> starting;

  /// True while the player waits for data.
  final ValueListenable<bool> buffering;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ListenableBuilder(
      listenable: Listenable.merge([starting, buffering]),
      builder: (_, _) => starting.value || buffering.value
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : const SizedBox.shrink(),
    ),
  );
}
