import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/backup.dart';
import 'package:streamora/app/backup_providers.dart';
import 'package:streamora/app/sync_client.dart';
import 'package:streamora/app/sync_host.dart';
import 'package:streamora/app/sync_host_screen.dart';
import 'package:streamora/app/sync_link.dart';
import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/shared/theme/app_theme.dart';

/// Talks to the device that shows the code. Override in tests.
final syncClientProvider = Provider<SyncClient Function(SyncLink)>(
  (ref) => NetworkSyncClient.new,
);

/// The link that opened the app. Override in tests.
final syncLinksProvider = Provider<SyncLinks>((ref) => const DeviceSyncLinks());

/// Opens the sync when the app is opened from the page of the code.
///
/// It wraps the home, so a link that arrives signed out waits until there
/// is an account.
class SyncLinkHost extends ConsumerStatefulWidget {
  /// Wraps [child].
  const new({required this.child, super.key});

  /// The home.
  final Widget child;

  @override
  ConsumerState<SyncLinkHost> createState() => _SyncLinkHostState();
}

class _SyncLinkHostState extends ConsumerState<SyncLinkHost> {
  late final SyncLinks _links;

  @override
  void initState() {
    super.initState();
    _links = ref.read(syncLinksProvider)..listen(() => unawaited(_open()));
    unawaited(_open());
  }

  @override
  void dispose() {
    _links.listen(null);
    super.dispose();
  }

  Future<void> _open() async {
    final link = SyncLink.parse(await _links.take() ?? '');
    if (link == null || !mounted) return;
    if (ref.read(authControllerProvider).value is DemoSession) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Entra con tu cuenta para sincronizar.')),
      );
      return;
    }
    // Leaves the player, or a sync with an older code.
    Navigator.of(context).popUntil((route) => route.isFirst);
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => SyncScreen(link: link)));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Which way the data goes.
enum SyncDirection {
  /// Both devices end with the data of both.
  both,

  /// The other device ends like this phone.
  toDevice,

  /// This phone ends like the other device.
  toPhone,
}

enum _Step { reading, choosing, syncing, done, problem }

/// Lets the phone choose what to pass between it and the device of [link].
class SyncScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({required this.link, super.key});

  /// The device that shows the code.
  final SyncLink link;

  @override
  ConsumerState<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends ConsumerState<SyncScreen> {
  late final SyncClient _client = ref.read(syncClientProvider)(widget.link);
  late final String _accountKey = ref.read(
    hiddenLiveCategoriesAccountKeyProvider,
  );

  _Step _step = _Step.reading;
  SyncDirection _direction = SyncDirection.both;
  SyncDevice? _device;
  BackupData _here = const BackupData();
  BackupData _there = const BackupData();
  String _message = '';
  bool _canRetry = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    setState(() => _step = _Step.reading);
    try {
      final (device, there) = await _client.read(_accountKey);
      final here = await ref.read(backupStoreProvider).load(_accountKey);
      if (!mounted) return;
      setState(() {
        _device = device;
        _there = there;
        _here = here;
        _step = _Step.choosing;
      });
    } on SyncException catch (error) {
      _showProblem(_explain(error.problem), retry: _worthRetrying(error));
    } on Object {
      _showProblem(_explain(SyncProblem.failed), retry: true);
    }
  }

  Future<void> _sync() async {
    setState(() => _step = _Step.syncing);
    final device = _device!;
    final store = ref.read(backupStoreProvider);
    Backup copyOf(BackupData data) =>
        Backup(accountKey: _accountKey, createdAt: DateTime.now(), data: data);
    try {
      switch (_direction) {
        case SyncDirection.both:
          final joined = _here.syncedWith(_there);
          // The other device first: if it cannot, this phone has not changed.
          await _client.finish(_accountKey, copyOf(joined));
          try {
            await store.restore(joined, _accountKey);
          } on Object {
            _showProblem(
              'Los datos ya están juntos en ${device.the}, pero no se han '
              'podido guardar en este móvil, que sigue como estaba. Crea otro '
              'código y vuelve a intentarlo.',
            );
            return;
          }
        case SyncDirection.toDevice:
          await _client.finish(_accountKey, copyOf(_here));
        case SyncDirection.toPhone:
          await store.restore(_there, _accountKey);
          try {
            await _client.finish(_accountKey, null);
          } on SyncException {
            // Only tells the other device that it is over.
          }
      }
      if (!mounted) return;
      reloadLocalData(ref);
      setState(() => _step = _Step.done);
    } on SyncException catch (error) {
      _showProblem(_explain(error.problem), retry: _worthRetrying(error));
    } on Object {
      _showProblem(
        'No se ha podido guardar en este móvil. No se ha cambiado nada.',
        retry: true,
      );
    }
  }

  void _showProblem(String message, {bool retry = false}) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _canRetry = retry;
      _step = _Step.problem;
    });
  }

  static bool _worthRetrying(SyncException error) =>
      error.problem == SyncProblem.unreachable ||
      error.problem == SyncProblem.failed;

  String _explain(SyncProblem problem) {
    final the = _device?.the ?? 'el otro aparato';
    return switch (problem) {
      SyncProblem.unreachable =>
        'No se puede conectar con $the. Comprueba que el código sigue en '
            'pantalla y que el móvil está en la misma red wifi. No se ha '
            'cambiado nada.',
      SyncProblem.wrongCode =>
        'Ese código ya no vale. Escanea el que hay ahora en pantalla. No se '
            'ha cambiado nada.',
      SyncProblem.otherAccount =>
        'Los dos aparatos usan cuentas distintas y sus títulos no '
            'coincidirían. Entra con la misma cuenta en los dos. No se ha '
            'cambiado nada.',
      SyncProblem.oldPhone =>
        'El otro aparato tiene una versión más nueva de Streamore. Actualiza '
            'la app en este móvil. No se ha cambiado nada.',
      SyncProblem.oldDevice =>
        'Este móvil tiene una versión más nueva de Streamore. Actualiza la '
            'app en $the. No se ha cambiado nada.',
      SyncProblem.failed =>
        'No se ha podido completar. No se ha cambiado nada.',
      SyncProblem.unknown =>
        'Se ha cortado la conexión y no se sabe si $the ha terminado: mira '
            'su pantalla. Este móvil no ha cambiado. Para repetirlo, crea '
            'otro código.',
    };
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step != _Step.syncing,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _device == null ? 'Sincronizar' : 'Sincronizar con ${_device!.the}',
          ),
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: switch (_step) {
              _Step.reading => const CircularProgressIndicator(),
              _Step.choosing || _Step.syncing => _Choice(
                device: _device!,
                here: _here,
                there: _there,
                direction: _direction,
                busy: _step == _Step.syncing,
                onDirection: (value) => setState(() => _direction = value),
                onSync: () => unawaited(_sync()),
              ),
              _Step.done => SyncNotice(
                icon: Icons.check_circle,
                title: 'Sincronizado',
                text: 'El móvil y ${_device!.the} tienen ya lo mismo.',
                action: 'Listo',
                onAction: () => Navigator.of(context).pop(),
              ),
              _Step.problem => SyncNotice(
                icon: Icons.sync_problem,
                text: _message,
                action: _canRetry ? 'Reintentar' : null,
                onAction: _canRetry ? () => unawaited(_read()) : null,
                onCancel: () => Navigator.of(context).pop(),
              ),
            },
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const new({
    required this.device,
    required this.here,
    required this.there,
    required this.direction,
    required this.busy,
    required this.onDirection,
    required this.onSync,
  });

  final SyncDevice device;
  final BackupData here;
  final BackupData there;
  final SyncDirection direction;
  final bool busy;
  final ValueChanged<SyncDirection> onDirection;
  final VoidCallback onSync;

  static String _capital(String text) =>
      text[0].toUpperCase() + text.substring(1);

  @override
  Widget build(BuildContext context) {
    final losing = direction == SyncDirection.toDevice
        ? device.the
        : 'este móvil';
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Table(
            columnWidths: const {0: FlexColumnWidth(2)},
            children: [
              TableRow(
                children: [
                  const SizedBox.shrink(),
                  const _Cell('Móvil', muted: true),
                  _Cell(device.title, muted: true),
                ],
              ),
              for (final (label, count) in [
                ('Seguir viendo', (BackupData d) => d.progress.length),
                ('Vistos', (BackupData d) => d.watched.length),
                ('Mi lista', (BackupData d) => d.items.length),
                (
                  'Canales favoritos',
                  (BackupData d) => d.channels.favorites.length,
                ),
                if (!here.hidden.isEmpty || !there.hidden.isEmpty)
                  ('Categorías ocultas', (BackupData d) => d.hidden.ids.length),
              ])
                TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(label),
                    ),
                    _Cell('${count(here)}'),
                    _Cell('${count(there)}'),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 20),
          _option(
            SyncDirection.both,
            Icons.sync,
            'Sincronizar los dos',
            'Junta todo. Los dos quedan con lo mismo.',
          ),
          _option(
            SyncDirection.toDevice,
            Icons.arrow_forward,
            'Del móvil ${device.toThe}',
            '${_capital(device.the)} queda igual que este móvil.',
          ),
          _option(
            SyncDirection.toPhone,
            Icons.arrow_back,
            '${_capital(device.fromThe)} al móvil',
            'Este móvil queda igual que ${device.the}.',
          ),
          if (direction != SyncDirection.both)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Se borrará lo que solo esté en $losing.',
                key: const Key('sync-warning'),
                style: const TextStyle(color: AppColors.live),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('sync-start'),
            onPressed: busy ? null : onSync,
            child: Text(switch (direction) {
              _ when busy => 'Sincronizando…',
              SyncDirection.both => 'Sincronizar',
              SyncDirection.toDevice => 'Pasar ${device.toThe}',
              SyncDirection.toPhone => 'Traer al móvil',
            }),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            clipBehavior: Clip.none,
            key: const Key('sync-cancel'),
            onPressed: busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }

  Widget _option(
    SyncDirection value,
    IconData icon,
    String title,
    String text,
  ) {
    final selected = value == direction;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: Material(
          color: selected ? AppColors.selectedTint : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.medium),
            side: BorderSide(
              color: selected ? AppColors.fill : AppColors.outline,
              width: selected ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('sync-${value.name}'),
            onTap: busy ? null : () => onDirection(value),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    icon,
                    color: selected ? AppColors.accent : AppColors.textMuted,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          text,
                          style: const TextStyle(color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const new(this.text, {this.muted = false});

  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text(
      text,
      textAlign: TextAlign.right,
      style: muted
          ? const TextStyle(color: AppColors.textMuted)
          : const TextStyle(fontWeight: FontWeight.w700),
    ),
  );
}
