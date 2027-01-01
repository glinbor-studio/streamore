import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/updates/domain/app_version.dart';
import 'package:streamora/features/updates/domain/update_release.dart';
import 'package:streamora/features/updates/presentation/update_dialog.dart';
import 'package:streamora/features/updates/presentation/update_providers.dart';
import 'package:streamora/shared/theme/app_theme.dart';

/// Fixed place to see updates: installed version, latest
/// available one with its notes, and Update or Check now. This is
/// where a silenced update stays reachable.
class UpdatesScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  /// Opens Streamore in Microsoft Store, where a pending update waits.
  Future<void> _openStore(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await ref.read(openStorePageProvider)();
    } on Object {
      messenger?.showSnackBar(
        const SnackBar(content: Text('No se pudo abrir Microsoft Store.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(updateControllerProvider);
    final controller = ref.read(updateControllerProvider.notifier);
    final installed = state.buildInfo.version;
    final latest = state.latest;
    final notes = latest == null ? '' : cleanReleaseNotes(latest.notes);
    return Scaffold(
      appBar: AppBar(title: const Text('Actualizaciones')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: [
              const Icon(
                Icons.system_update_alt,
                size: 48,
                color: AppColors.accent,
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  installed == null
                      ? 'Versión de prueba'
                      : 'Versión instalada: ${installed.label}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 24),
              if (state.buildInfo.channel == UpdateChannel.store) ...[
                const Text(
                  'Las actualizaciones llegan desde Microsoft Store.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Center(
                  child: OutlinedButton.icon(
                    clipBehavior: Clip.none,
                    key: const Key('updates-open-store'),
                    icon: const Icon(Icons.storefront_outlined),
                    label: const Text('Abrir Microsoft Store'),
                    onPressed: () => unawaited(_openStore(context, ref)),
                  ),
                ),
              ] else if (state.buildInfo.channel == UpdateChannel.test)
                const Text(
                  'Esta es una versión de prueba: no avisa de '
                  'actualizaciones.',
                  textAlign: TextAlign.center,
                )
              else if (state.pending && latest != null) ...[
                Text(
                  'Actualización disponible: ${latest.version.label}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 12),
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
              ] else
                const Text(
                  'No hay actualizaciones pendientes.',
                  textAlign: TextAlign.center,
                ),
              if (state.downloading) ...[
                const SizedBox(height: 24),
                LinearProgressIndicator(value: state.progress),
                const SizedBox(height: 8),
                Text(
                  state.progress == null
                      ? 'Descargando la actualización…'
                      : 'Descargando la actualización… '
                            '${(state.progress! * 100).round()} %',
                  textAlign: TextAlign.center,
                ),
              ],
              if (state.message != null) ...[
                const SizedBox(height: 24),
                Text(state.message!, textAlign: TextAlign.center),
              ],
              const SizedBox(height: 32),
              if (state.pending)
                FilledButton(
                  key: const Key('updates-update'),
                  autofocus: true,
                  onPressed: state.downloading && !state.isTelevision
                      ? null
                      : () => unawaited(controller.update()),
                  child: const Text('Actualizar'),
                ),
              if (state.buildInfo.canCheck) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  clipBehavior: Clip.none,
                  key: const Key('updates-check'),
                  onPressed: state.checking || state.downloading
                      ? null
                      : () => unawaited(controller.checkNow()),
                  child: Text(state.checking ? 'Comprobando…' : 'Buscar ahora'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
