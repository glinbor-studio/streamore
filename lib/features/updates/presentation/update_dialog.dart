import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/updates/domain/update_release.dart';
import 'package:streamora/features/updates/presentation/update_providers.dart';
import 'package:streamora/shared/theme/app_theme.dart';

/// Plan B on a television whose installer does not open: the
/// Downloader code always fetches the latest release.
const downloaderFallback =
    'Si no se abre el instalador, usa Downloader con el código 4392890.';

/// Shows the update notice over the home shell. Later and No
/// close it; Update downloads in place and reports the result.
Future<void> showUpdateNoticeDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => Consumer(
      builder: (context, ref, _) {
        final state = ref.watch(updateControllerProvider);
        final controller = ref.read(updateControllerProvider.notifier);
        return UpdateNoticeDialog(
          state: state,
          onUpdate: () => unawaited(controller.update()),
          onLater: () => Navigator.of(context).pop(),
          onDismiss: () {
            unawaited(controller.dismiss());
            Navigator.of(context).pop();
          },
        );
      },
    ),
  );
}

/// The notice itself: new version, what it includes and the
/// Update / Later / No actions.
class UpdateNoticeDialog extends StatelessWidget {
  /// Creates the dialog.
  const new({
    required this.state,
    required this.onUpdate,
    required this.onLater,
    required this.onDismiss,
    super.key,
  });

  /// Current update state.
  final UpdateState state;

  /// Called when Update is picked.
  final VoidCallback onUpdate;

  /// Called when Later is picked: prompts again next opening.
  final VoidCallback onLater;

  /// Called when No is picked: silences this version.
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final latest = state.latest;
    final notes = latest == null ? '' : cleanReleaseNotes(latest.notes);
    return AlertDialog(
      key: const Key('update-notice-dialog'),
      title: Text(
        latest == null
            ? 'Actualización disponible'
            : 'Actualización disponible: ${latest.version.label}',
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (notes.isNotEmpty) ...[
                const Text(
                  'Lo nuevo que incluye:',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(notes),
              ],
              if (state.isTelevision) ...[
                const SizedBox(height: 16),
                const Text(
                  downloaderFallback,
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ],
              if (state.downloading) ...[
                const SizedBox(height: 16),
                LinearProgressIndicator(value: state.progress),
                const SizedBox(height: 8),
                Text(
                  state.progress == null
                      ? 'Descargando la actualización…'
                      : 'Descargando la actualización… '
                            '${(state.progress! * 100).round()} %',
                ),
              ],
              if (state.message != null) ...[
                const SizedBox(height: 16),
                Text(state.message!),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          clipBehavior: Clip.none,
          key: const Key('update-dismiss'),
          onPressed: state.downloading ? null : onDismiss,
          child: const Text('No'),
        ),
        TextButton(
          clipBehavior: Clip.none,
          key: const Key('update-later'),
          onPressed: state.downloading ? null : onLater,
          child: const Text('Más tarde'),
        ),
        FilledButton(
          key: const Key('update-now'),
          autofocus: true,
          // Disabling it would drop the remote's focus. A second
          // press while downloading does nothing.
          onPressed: state.downloading && !state.isTelevision ? null : onUpdate,
          child: const Text('Actualizar'),
        ),
      ],
    );
  }
}
