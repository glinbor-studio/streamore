import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/backup.dart';
import 'package:streamora/app/backup_providers.dart';
import 'package:streamora/app/sync_host.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/qr_code.dart';

/// Opens the sync in the home network. Override in tests.
final syncHostStarterProvider = Provider<SyncHostStarter>(
  (ref) => startSyncHost,
);

enum _Step { starting, noNetwork, waiting, connected, done, expired }

/// Shows the code that the phone scans to sync with this device.
class SyncHostScreen extends ConsumerStatefulWidget {
  /// Creates the screen for this [device].
  const new({required this.device, super.key});

  /// This device.
  final SyncDevice device;

  @override
  ConsumerState<SyncHostScreen> createState() => _SyncHostScreenState();
}

class _SyncHostScreenState extends ConsumerState<SyncHostScreen> {
  _Step _step = _Step.starting;
  SyncHostSession? _session;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  @override
  void dispose() {
    unawaited(_session?.close());
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _step = _Step.starting);
    final accountKey = ref.read(hiddenLiveCategoriesAccountKeyProvider);
    final store = ref.read(backupStoreProvider);
    final session = await ref.read(syncHostStarterProvider)(
      SyncHostEvents(
        device: widget.device,
        accountKey: accountKey,
        load: () async => Backup(
          accountKey: accountKey,
          createdAt: DateTime.now(),
          data: await store.load(accountKey),
        ),
        restore: (data) async {
          // Leaving the screen is the way to say no.
          if (!mounted) throw StateError('closed');
          await store.restore(data, accountKey);
          if (mounted) reloadLocalData(ref);
        },
        onConnected: () => _show(_Step.connected),
        onDone: () => _show(_Step.done),
        onExpired: () => _show(_Step.expired),
      ),
    );
    if (!mounted) {
      await session?.close();
      return;
    }
    _session = session;
    _show(session == null ? _Step.noNetwork : _Step.waiting);
  }

  void _show(_Step step) {
    if (mounted) setState(() => _step = step);
  }

  @override
  Widget build(BuildContext context) {
    final the = widget.device.the;
    return Scaffold(
      appBar: AppBar(title: const Text('Sincronizar con el móvil')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: switch (_step) {
            _Step.starting => const CircularProgressIndicator(),
            _Step.waiting || _Step.connected => _Code(
              link: _session!.link,
              device: widget.device,
              connected: _step == _Step.connected,
            ),
            _Step.noNetwork => SyncNotice(
              icon: Icons.wifi_off,
              text:
                  'No hay conexión con la red de casa. Conecta $the por wifi '
                  'o cable y vuelve a intentarlo.',
              action: 'Reintentar',
              onAction: () => unawaited(_start()),
              onCancel: () => Navigator.of(context).pop(),
            ),
            _Step.expired => SyncNotice(
              icon: Icons.timer_off_outlined,
              text: 'El código ha caducado. Crea otro para seguir.',
              action: 'Crear otro código',
              onAction: () => unawaited(_start()),
              onCancel: () => Navigator.of(context).pop(),
            ),
            _Step.done => SyncNotice(
              icon: Icons.check_circle,
              title: 'Sincronizado',
              text: 'Ya puedes seguir donde lo dejaste.',
              action: 'Listo',
              onAction: () => Navigator.of(context).pop(),
            ),
          },
        ),
      ),
    );
  }
}

class _Code extends StatelessWidget {
  const new({
    required this.link,
    required this.device,
    required this.connected,
  });

  final String link;
  final SyncDevice device;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 48,
      runSpacing: 24,
      children: [
        QrCodeImage(key: const Key('sync-qr'), data: link),
        SizedBox(
          width: 380,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('1. Conecta el móvil a la misma red que ${device.the}.'),
              const SizedBox(height: 8),
              const Text('2. Abre la cámara y apunta al código.'),
              const SizedBox(height: 8),
              const Text('3. Pulsa «Abrir en Streamore» y elige qué pasar.'),
              const SizedBox(height: 20),
              if (connected)
                Semantics(
                  liveRegion: true,
                  child: const Row(
                    children: [
                      Icon(Icons.phone_android, color: AppColors.accent),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text('Móvil conectado. Elige en él qué pasar.'),
                      ),
                    ],
                  ),
                )
              else
                const Text(
                  'El móvil tiene que usar la misma cuenta de IPTV. El código '
                  'sirve una vez y caduca en 10 minutos.',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              if (device == SyncDevice.pc) ...[
                const SizedBox(height: 8),
                const Text(
                  'Si Windows pregunta, permite el acceso a la red. Sin él, el '
                  'móvil no puede conectar.',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ],
              const SizedBox(height: 24),
              OutlinedButton(
                clipBehavior: Clip.none,
                key: const Key('sync-cancel'),
                autofocus: true,
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Something to read and one thing to do about it.
class SyncNotice extends StatelessWidget {
  /// Creates the notice.
  const new({
    required this.icon,
    required this.text,
    this.title,
    this.action,
    this.onAction,
    this.onCancel,
    super.key,
  });

  /// Icon on top.
  final IconData icon;

  /// Headline of a good result.
  final String? title;

  /// What has happened.
  final String text;

  /// Label of the main button.
  final String? action;

  /// What the main button does.
  final VoidCallback? onAction;

  /// Leaves the screen.
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 420),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(
          icon,
          size: 56,
          color: title == null ? AppColors.textMuted : AppColors.accent,
        ),
        const SizedBox(height: 16),
        if (title case final title?) ...[
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
        ],
        Semantics(
          liveRegion: true,
          child: Text(text, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 24),
        if (action case final action?)
          FilledButton(
            key: const Key('sync-action'),
            autofocus: true,
            onPressed: onAction,
            child: Text(action),
          ),
        if (onCancel != null) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            clipBehavior: Clip.none,
            key: const Key('sync-cancel'),
            autofocus: action == null,
            onPressed: onCancel,
            child: Text(action == null ? 'Cerrar' : 'Cancelar'),
          ),
        ],
      ],
    ),
  );
}
