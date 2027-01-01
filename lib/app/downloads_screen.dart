import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/download_button.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/features/catalog/presentation/playback_targets.dart';
import 'package:streamora/features/downloads/domain/byte_format.dart';
import 'package:streamora/features/downloads/domain/download_item.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/artwork.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// The downloads folder of Mi lista: what is saved on the device and what is
/// on its way.
class DownloadsScreen extends ConsumerWidget {
  /// Creates the screen. [onBack] shows a header with a back arrow.
  const new({this.onBack, super.key});

  /// Called by the back arrow of the header.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.watch(downloadManagerProvider);
    final items = ref.watch(downloadsProvider).value ?? manager.items;

    final body = items.isEmpty
        ? const EmptyView(
            icon: Icons.download_outlined,
            message: 'Aún no has descargado nada.',
          )
        : CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                sliver: SliverConstrainedCrossAxis(
                  maxExtent: wideListMaxWidth,
                  sliver: SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (context, i) => _DownloadTile(item: items[i]),
                  ),
                ),
              ),
            ],
          );
    final back = onBack;
    if (back == null) return SafeArea(child: body);

    return Column(
      children: [
        const TopPad(),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Row(
            children: [
              IconButton(
                autofocus: true,
                key: const Key('library-back'),
                tooltip: 'Volver a Mi lista',
                icon: const Icon(Icons.arrow_back),
                onPressed: back,
              ),
              Expanded(
                child: Text(
                  'Descargas',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: body),
      ],
    );
  }
}

class _DownloadTile extends ConsumerWidget {
  const new({required this.item});

  final DownloadItem item;

  String get _status {
    final size = item.totalBytes;
    return switch (item.status) {
      DownloadStatus.queued => 'En cola',
      DownloadStatus.downloading =>
        item.fraction == null
            ? 'Descargando · ${formatBytes(item.receivedBytes)}'
            : 'Descargando ${(item.fraction! * 100).floor()}% · '
                  '${formatBytes(item.receivedBytes)} de '
                  '${formatBytes(size!)}',
      DownloadStatus.completed =>
        size == null ? 'Descargado' : 'Descargado · ${formatBytes(size)}',
      DownloadStatus.failed => 'Falló la descarga',
    };
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    if (item.status != DownloadStatus.completed) return;
    final path = await ref.read(downloadManagerProvider).localPath(item.key);
    if (!context.mounted) return;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se encuentra el archivo.')),
      );
      return;
    }
    play(
      context,
      PlaybackTarget(
        kind: item.kind,
        id: item.id,
        title: item.title,
        subtitle: item.subtitle,
        seriesId: item.seriesId,
        url: path,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.read(downloadManagerProvider);
    final key = item.key;
    final cover = ref.watch(downloadCoversProvider).value?[key];
    // Windows and the TV: bigger, to read from further away.
    final large = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    final small = large ? 14.0 : 12.0;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.medium),
        onTap: () => unawaited(_open(context, ref)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.medium),
                      child: SizedBox(
                        width: large ? 72 : 48,
                        height: large ? 108 : 72,
                        child: Artwork(
                          title: item.title,
                          imageUrl: cover,
                          showTitle: false,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: large ? 17 : 14,
                          ),
                        ),
                        if (item.subtitle != null)
                          Text(
                            item.subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: small,
                            ),
                          ),
                        const SizedBox(height: 2),
                        Text(
                          _status,
                          style: TextStyle(
                            color: item.status == DownloadStatus.failed
                                ? AppColors.live
                                : AppColors.textMuted,
                            fontSize: small,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (item.status == DownloadStatus.failed)
                    IconButton(
                      key: Key('download-retry-$key'),
                      tooltip: 'Reintentar',
                      icon: const Icon(Icons.refresh),
                      onPressed: () => unawaited(manager.retry(key)),
                    ),
                  if (item.status == DownloadStatus.queued ||
                      item.status == DownloadStatus.downloading)
                    IconButton(
                      key: Key('download-cancel-$key'),
                      tooltip: 'Cancelar',
                      icon: const Icon(Icons.close),
                      onPressed: () => unawaited(manager.remove(key)),
                    )
                  else
                    IconButton(
                      key: Key('download-delete-$key'),
                      tooltip: 'Eliminar',
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.live,
                      ),
                      onPressed: () async {
                        if (item.status != DownloadStatus.completed ||
                            await confirmDeleteDownload(context)) {
                          await manager.remove(key);
                        }
                      },
                    ),
                ],
              ),
              if (item.status == DownloadStatus.downloading) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: LinearProgressIndicator(
                    value: item.fraction,
                    color: AppColors.accent,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
