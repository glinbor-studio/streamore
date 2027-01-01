import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/backup.dart';
import 'package:streamora/app/backup_files.dart';
import 'package:streamora/app/backup_providers.dart';
import 'package:streamora/app/sync_host.dart';
import 'package:streamora/app/sync_host_screen.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/shared/theme/app_theme.dart';

/// Saves and opens files. Override in tests.
final backupFilesProvider = Provider<BackupFiles>(
  (ref) => const DeviceBackupFiles(),
);

/// Passes the local data of the account to another device, or to a file and
/// back.
class BackupScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;
  String? _message;

  String get _accountKey => ref.read(hiddenLiveCategoriesAccountKeyProvider);

  /// Runs [action] with the buttons off and shows the message it returns.
  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      message = await action();
    } on BackupException catch (error) {
      message = switch (error.problem) {
        BackupProblem.damaged =>
          'Ese archivo no es una copia de Streamore o está dañado. '
              'No se ha cambiado nada.',
        BackupProblem.tooLarge =>
          'Ese archivo es demasiado grande para ser una copia de Streamore. '
              'No se ha cambiado nada.',
        BackupProblem.newerVersion =>
          'Esa copia es de una versión más nueva de Streamore. '
              'Actualiza la app y vuelve a intentarlo.',
      };
    } on NoFilePickerException {
      message =
          'Este dispositivo no tiene ninguna app para elegir archivos. '
          'Instala un explorador de archivos y vuelve a intentarlo.';
    } on Object {
      message = 'No se ha podido completar. Tus datos siguen como estaban.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  Future<String?> _export() async {
    final now = DateTime.now();
    final backup = Backup(
      accountKey: _accountKey,
      createdAt: now,
      data: await ref.read(backupStoreProvider).load(_accountKey),
    );
    final day = now.toIso8601String().substring(0, 10);
    final saved = await ref
        .read(backupFilesProvider)
        .save('streamore-copia-$day.json', backup.encode());
    return saved ? 'Copia guardada.' : null;
  }

  Future<String?> _restore() async {
    final bytes = await ref.read(backupFilesProvider).open();
    if (bytes == null || !mounted) return null;
    final backup = Backup.decode(bytes);
    if (backup.accountKey != _accountKey) {
      return 'Esta copia es de otra cuenta y sus títulos no coincidirían con '
          'los tuyos. Entra con la misma cuenta con la que la hiciste. '
          'No se ha cambiado nada.';
    }
    final replace = await showDialog<bool>(
      context: context,
      builder: (_) => _RestoreDialog(backup: backup),
    );
    if (replace == null || !mounted) return null;
    final store = ref.read(backupStoreProvider);
    await store.restore(
      replace
          ? backup.data
          : (await store.load(_accountKey)).mergedWith(backup.data),
      _accountKey,
    );
    if (mounted) reloadLocalData(ref);
    return 'Copia restaurada.';
  }

  @override
  Widget build(BuildContext context) {
    // The phone scans: the code is shown on the screens it cannot carry.
    final device = ref.watch(televisionProvider).value ?? false
        ? SyncDevice.tv
        : defaultTargetPlatform == TargetPlatform.windows
        ? SyncDevice.pc
        : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Sincronizar y copia')),
      // From the top, not centred: a centred block moved up when the
      // message below the buttons appeared.
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 608),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: [
              if (device == null)
                const _Section(
                  icon: Icons.sync,
                  title: 'Sincronizar con la tele o el PC',
                  text:
                      'En la tele o el PC, abre «Sincronizar y copia», pulsa '
                      '«Mostrar el código» y escanéalo con la cámara de este '
                      'móvil.',
                )
              else ...[
                const _Section(
                  icon: Icons.sync,
                  title: 'Sincronizar con el móvil',
                  text:
                      'Pasa lo que estás viendo, Mi lista y tus favoritos '
                      'entre este aparato y el móvil.',
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('sync-show-code'),
                  autofocus: true,
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SyncHostScreen(device: device),
                          ),
                        ),
                  child: const Text('Mostrar el código'),
                ),
              ],
              const SizedBox(height: 24),
              const Divider(height: 1),
              const SizedBox(height: 24),
              const _Section(
                icon: Icons.save_alt,
                title: 'Copia en un archivo',
                text:
                    'Para guardarla o recuperarla si reinstalas la app. '
                    'Incluye los nombres de lo que estás viendo, pero no tu '
                    'contraseña ni las descargas.',
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      clipBehavior: Clip.none,
                      key: const Key('backup-export'),
                      autofocus: device == null,
                      onPressed: _busy ? null : () => unawaited(_run(_export)),
                      child: const Text('Exportar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      clipBehavior: Clip.none,
                      key: const Key('backup-restore'),
                      onPressed: _busy ? null : () => unawaited(_run(_restore)),
                      child: const Text('Restaurar'),
                    ),
                  ),
                ],
              ),
              if (_message case final message?) ...[
                const SizedBox(height: 24),
                Semantics(
                  liveRegion: true,
                  child: Text(message, textAlign: TextAlign.center),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const new({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 28, color: AppColors.accent),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(text, style: const TextStyle(color: AppColors.textMuted)),
          ],
        ),
      ),
    ],
  );
}

/// Shows what the copy holds and asks how to restore it: true replaces,
/// false combines and null leaves everything as it is.
class _RestoreDialog extends StatelessWidget {
  const new({required this.backup});

  final Backup backup;

  static String _count(int n, String one, String many) =>
      '$n ${n == 1 ? one : many}';

  @override
  Widget build(BuildContext context) {
    final data = backup.data;
    final at = backup.createdAt.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final date =
        '${two(at.day)}/${two(at.month)}/${at.year}, '
        '${two(at.hour)}:${two(at.minute)}';
    return AlertDialog(
      scrollable: true,
      title: const Text('¿Restaurar esta copia?'),
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 440),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Es del $date y contiene:'),
          const SizedBox(height: 12),
          for (final line in [
            '${data.progress.length} en Seguir viendo',
            _count(data.watched.length, 'marca de visto', 'marcas de visto'),
            _count(
              data.items.length,
              'título en Mi lista',
              'títulos en Mi lista',
            ),
            if (data.folders.isNotEmpty)
              _count(data.folders.length, 'carpeta', 'carpetas'),
            _count(
              data.channels.favorites.length,
              'canal favorito',
              'canales favoritos',
            ),
            if (!data.hidden.isEmpty)
              _count(
                data.hidden.ids.length,
                'categoría oculta',
                'categorías ocultas',
              ),
          ])
            Text('• $line'),
          const SizedBox(height: 16),
          const Text(
            'Si reemplazas, se borra antes lo que tienes ahora.',
            style: TextStyle(color: AppColors.textMuted),
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('restore-merge'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Combinar con lo que tengo'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            clipBehavior: Clip.none,
            key: const Key('restore-replace'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Reemplazar lo que tengo',
              style: TextStyle(color: AppColors.live),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            clipBehavior: Clip.none,
            key: const Key('restore-cancel'),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }
}
