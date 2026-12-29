import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/features/downloads/domain/download_item.dart';
import 'package:streamora/shared/theme/app_theme.dart';

/// Smallest comfortable touch target, in logical pixels.
const double _touchTarget = 48;

/// Button that downloads a movie or episode for offline viewing.
///
/// Its look follows the download: offer, waiting, progress, done, failed.
/// Tapping while it runs cancels it, and tapping a finished one asks before
/// deleting the file.
class DownloadButton extends ConsumerWidget {
  /// Creates the button for [item].
  ///
  /// With [compact] it is an icon with a tooltip, for crowded bars.
  const new({
    required this.item,
    this.compact = false,
    this.outlined = false,
    this.dense = false,
    super.key,
  });

  /// What to download.
  final DownloadItem item;

  /// Whether to show only an icon.
  final bool compact;

  /// With [compact], draws the icon inside a border like the outlined
  /// buttons around it.
  final bool outlined;

  /// With [compact], a small icon button, for sitting over a thumbnail.
  final bool dense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fresh = item;
    final manager = ref.watch(downloadManagerProvider);
    final items = ref.watch(downloadsProvider).value ?? manager.items;
    DownloadItem? current;
    for (final candidate in items) {
      if (candidate.key == fresh.key) current = candidate;
    }
    final status = current?.status;

    final (icon, label) = switch (status) {
      null => (const Icon(Icons.download_outlined), 'Descargar'),
      DownloadStatus.queued => (const Icon(Icons.hourglass_empty), 'En cola'),
      DownloadStatus.downloading => (
        _Progress(value: current!.fraction, size: dense ? 14 : 20),
        _percent(current),
      ),
      DownloadStatus.completed => (
        const Icon(Icons.download_done, color: AppColors.accent),
        'Descargado',
      ),
      DownloadStatus.failed => (
        const Icon(Icons.error_outline, color: AppColors.live),
        'Reintentar',
      ),
    };

    Future<void> onPressed() async {
      switch (status) {
        case null:
          await manager.enqueue(fresh);
        case DownloadStatus.failed:
          await manager.retry(fresh.key);
        case DownloadStatus.queued || DownloadStatus.downloading:
          await manager.remove(fresh.key);
        case DownloadStatus.completed:
          if (await confirmDeleteDownload(context) && context.mounted) {
            await manager.remove(fresh.key);
          }
      }
    }

    if (compact) {
      void press() => unawaited(onPressed());
      return outlined
          ? IconButton.outlined(
              key: const Key('download-button'),
              tooltip: label,
              icon: icon,
              // Same height as the filled and outlined buttons beside it.
              style: IconButton.styleFrom(
                minimumSize: const Size.square(_touchTarget),
              ),
              onPressed: press,
            )
          : IconButton(
              key: const Key('download-button'),
              tooltip: label,
              color: Colors.white,
              // Dense: a small badge for a thumbnail, inside a full-size
              // touch target.
              iconSize: dense ? 16 : null,
              padding: dense ? EdgeInsets.zero : null,
              constraints: dense
                  ? const BoxConstraints.tightFor(
                      width: _touchTarget,
                      height: _touchTarget,
                    )
                  : null,
              icon: dense ? _Badge(child: icon) : icon,
              onPressed: press,
            );
    }
    return OutlinedButton.icon(
      clipBehavior: Clip.none,
      key: const Key('download-button'),
      onPressed: () => unawaited(onPressed()),
      icon: icon,
      label: Text(label),
    );
  }

  String _percent(DownloadItem current) {
    final fraction = current.fraction;
    return fraction == null
        ? 'Descargando'
        : 'Descargando ${(fraction * 100).floor()}%';
  }
}

/// Dark round backdrop that keeps the icon readable over a thumbnail.
class _Badge extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.black54,
      shape: BoxShape.circle,
    ),
    child: SizedBox.square(dimension: 32, child: Center(child: child)),
  );
}

class _Progress extends StatelessWidget {
  const new({required this.value, required this.size});

  final double? value;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CircularProgressIndicator(
      value: value,
      strokeWidth: size < 18 ? 2 : 2.5,
      color: AppColors.accent,
    ),
  );
}

/// Asks whether to delete a finished download.
Future<bool> confirmDeleteDownload(BuildContext context) async {
  final delete = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('¿Eliminar la descarga?'),
      content: const Text('Se borrará el archivo del dispositivo.'),
      actions: [
        TextButton(
          clipBehavior: Clip.none,
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Conservar'),
        ),
        TextButton(
          clipBehavior: Clip.none,
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text(
            'Eliminar',
            style: TextStyle(color: AppColors.live),
          ),
        ),
      ],
    ),
  );
  return delete ?? false;
}
