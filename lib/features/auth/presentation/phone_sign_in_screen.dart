import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';
import 'package:streamora/features/auth/domain/phone_sign_in.dart';
import 'package:streamora/features/auth/presentation/auth_failure_message.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/shared/theme/app_theme.dart';

enum _Step { starting, noNetwork, waiting, checking, expired }

/// Shows a QR code to type the account in the phone. Pops with true once
/// the account has been accepted.
class PhoneSignInScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({this.m3u, super.key});

  /// Only kind of account to accept, or null for both.
  final bool? m3u;

  @override
  ConsumerState<PhoneSignInScreen> createState() => _PhoneSignInScreenState();
}

class _PhoneSignInScreenState extends ConsumerState<PhoneSignInScreen> {
  _Step _step = _Step.starting;
  PhoneSignInSession? _session;
  String? _error;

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
    setState(() {
      _step = _Step.starting;
      _error = null;
    });
    final session = await ref.read(phoneSignInStarterProvider)(
      onAccount: _receive,
      onExpired: _expire,
      m3u: widget.m3u,
    );
    if (!mounted) {
      await session?.close();
      return;
    }
    setState(() {
      _session = session;
      _step = session == null ? _Step.noNetwork : _Step.waiting;
    });
  }

  void _expire() {
    // An account being checked decides by itself what comes next.
    if (!mounted) return;
    _session = null;
    if (_step != _Step.checking) setState(() => _step = _Step.expired);
  }

  Future<String?> _receive(PhoneAccount account) async {
    if (!mounted) return 'La tele ya no espera ninguna cuenta.';
    setState(() {
      _step = _Step.checking;
      _error = null;
    });
    final controller = ref.read(authControllerProvider.notifier);
    final failure = account.m3u
        ? await controller.loginM3u(
            playlistUrl: account.playlistUrl,
            epgUrl: account.epgUrl,
          )
        : await controller.login(
            server: account.server,
            username: account.username,
            password: account.password,
          );
    final error = failure == null ? null : authFailureMessage(failure.type);
    if (!mounted) return error;
    if (error == null) {
      Navigator.of(context).pop(true);
      return null;
    }
    setState(() {
      _step = _session == null ? _Step.expired : _Step.waiting;
      _error = error;
    });
    return error;
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return PopScope(
      canPop: _step != _Step.checking,
      child: Scaffold(
        appBar: AppBar(title: const Text('Usar el móvil')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: switch (_step) {
              _Step.starting => const CircularProgressIndicator(),
              _Step.noNetwork => _Notice(
                icon: Icons.wifi_off,
                text:
                    'La tele no está conectada a la red de casa. Conéctala '
                    'por wifi o cable y vuelve a intentarlo.',
                action: 'Reintentar',
                onAction: _start,
              ),
              _Step.expired => _Notice(
                icon: Icons.timer_off_outlined,
                text: 'El código ha caducado. Crea otro para seguir.',
                action: 'Crear otro código',
                onAction: _start,
              ),
              _Step.waiting || _Step.checking when session != null => _Code(
                session: session,
                checking: _step == _Step.checking,
                error: _error,
              ),
              _ => const CircularProgressIndicator(),
            },
          ),
        ),
      ),
    );
  }
}

class _Code extends StatelessWidget {
  const new({required this.session, required this.checking, this.error});

  final PhoneSignInSession session;
  final bool checking;
  final String? error;

  @override
  Widget build(BuildContext context) {
    const strong = TextStyle(fontSize: 20, fontWeight: FontWeight.w700);
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 48,
      runSpacing: 24,
      children: [
        Semantics(
          image: true,
          label: 'Código QR para abrir la página en el móvil',
          child: CustomPaint(
            key: const Key('phone-qr'),
            size: const Size.square(260),
            painter: _QrPainter(
              '${session.address}/#${session.code.replaceAll('-', '')}',
            ),
          ),
        ),
        SizedBox(
          width: 380,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('1. Conecta el móvil a la misma red que la tele.'),
              const SizedBox(height: 8),
              const Text('2. Abre la cámara y apunta al código.'),
              const SizedBox(height: 8),
              const Text(
                '3. Escribe allí los datos y pulsa «Enviar a la tele».',
              ),
              const SizedBox(height: 20),
              const Text(
                'Si la cámara no lo lee, abre esta dirección en el navegador '
                'del móvil y escribe el código:',
                style: TextStyle(color: AppColors.textMuted),
              ),
              const SizedBox(height: 8),
              Text(session.address.replaceFirst('http://', ''), style: strong),
              Text(session.code, style: strong),
              const SizedBox(height: 16),
              if (checking)
                const Row(
                  children: [
                    SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 12),
                    Text('Comprobando la cuenta…'),
                  ],
                )
              else if (error != null)
                Text(
                  '$error Corrígelo en el móvil y envíalo otra vez.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                )
              else
                const Text(
                  'El código sirve una vez y caduca en 10 minutos.',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              const SizedBox(height: 20),
              const _BackButton(autofocus: true),
            ],
          ),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const new({
    required this.icon,
    required this.text,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 420),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(icon, size: 48, color: AppColors.textMuted),
        const SizedBox(height: 16),
        Text(text, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        FilledButton(
          key: const Key('phone-retry'),
          autofocus: true,
          onPressed: onAction,
          child: Text(action),
        ),
        const SizedBox(height: 12),
        const _BackButton(),
      ],
    ),
  );
}

class _BackButton extends StatelessWidget {
  const new({this.autofocus = false});

  final bool autofocus;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    clipBehavior: Clip.none,
    key: const Key('phone-back'),
    autofocus: autofocus,
    onPressed: () => Navigator.of(context).maybePop(),
    child: const Text('Escribir con el mando'),
  );
}

/// Black on white with the margin readers need, whatever the theme.
class _QrPainter extends CustomPainter {
  new(this.data)
    : _image = QrImage(QrCode(payload: QrPayload.fromString(data)));

  final String data;
  final QrImage _image;

  @override
  void paint(Canvas canvas, Size size) {
    const margin = 4;
    final module = size.width / (_image.moduleCount + margin * 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      Paint()..color = Colors.white,
    );
    final dark = Path();
    for (var row = 0; row < _image.moduleCount; row++) {
      for (var column = 0; column < _image.moduleCount; column++) {
        if (!_image.isDark(row, column)) continue;
        dark.addRect(
          Rect.fromLTWH(
            (column + margin) * module,
            (row + margin) * module,
            module,
            module,
          ),
        );
      }
    }
    canvas.drawPath(
      dark,
      Paint()
        ..color = Colors.black
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) => oldDelegate.data != data;
}
