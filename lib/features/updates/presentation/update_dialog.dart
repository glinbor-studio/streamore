import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/updates/domain/update_release.dart';
import 'package:streamora/features/updates/presentation/update_providers.dart';
import 'package:streamora/shared/theme/app_theme.dart';

/// Downloader code that always fetches the latest release on a
/// television.
const downloaderCode = '4392890';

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
/// Update / Later / No actions. On television it shows the
/// Downloader code big instead of downloading.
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
                  'En la tele se actualiza con Downloader. '
                  'Teclea este código:',
                ),
                const SizedBox(height: 8),
                const Center(
                  child: Text(
                    downloaderCode,
                    key: Key('update-downloader-code'),
                    style: TextStyle(
                      fontSize: 44,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 6,
                      color: AppColors.accent,
                    ),
                  ),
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
        if (!state.isTelevision)
          FilledButton(
            key: const Key('update-now'),
            autofocus: true,
            onPressed: state.downloading ? null : onUpdate,
            child: const Text('Actualizar'),
          ),
      ],
    );
  }
}
