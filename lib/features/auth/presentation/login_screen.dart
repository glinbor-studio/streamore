import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/auth/domain/auth_failure.dart';
import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/directional_text_field.dart';
import 'package:streamora/shared/widgets/logo.dart';
import 'package:streamora/shared/widgets/selector_tile.dart';

/// Login form: Xtream or M3U playlist, with a Demo Mode button.
///
/// With [editing] it changes the details of that account instead.
class LoginScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({this.editing, this.onEdited, super.key});

  /// Account whose details are being changed, or null to sign in.
  final AuthSession? editing;

  /// Called once the new details have been accepted and stored.
  final Future<void> Function()? onEdited;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _server = TextEditingController();
  final _username = TextEditingController();
  final _playlistUrl = TextEditingController();
  final _epgUrl = TextEditingController();
  bool _m3u = false;
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  // One directional focus node per field, so a remote can always
  // leave a field with down/up instead of staying trapped in the
  // on-screen keyboard.
  late final FocusNode _serverFocus = directionalTextFocusNode(_server);
  late final FocusNode _usernameFocus = directionalTextFocusNode(_username);
  late final FocusNode _passwordFocus = directionalTextFocusNode(_password);
  late final FocusNode _playlistFocus = directionalTextFocusNode(_playlistUrl);
  late final FocusNode _epgFocus = directionalTextFocusNode(_epgUrl);

  @override
  void initState() {
    super.initState();
    final rejection = ref.read(authControllerProvider.notifier).rejection;
    if (rejection != null) _error = _message(rejection);
    switch (widget.editing) {
      case XtreamSession(:final credentials):
        _server.text = credentials.server;
        _username.text = credentials.username;
        _password.text = credentials.password;
      case M3uSession(:final source):
        _m3u = true;
        _playlistUrl.text = source.playlistUrl;
        _epgUrl.text = source.epgUrl ?? '';
      case DemoSession() || null:
    }
  }

  @override
  void dispose() {
    _serverFocus.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    _playlistFocus.dispose();
    _epgFocus.dispose();
    _server.dispose();
    _username.dispose();
    _playlistUrl.dispose();
    _epgUrl.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final controller = ref.read(authControllerProvider.notifier);
    final failure = _m3u
        ? await controller.loginM3u(
            playlistUrl: _playlistUrl.text,
            epgUrl: _epgUrl.text,
          )
        : await controller.login(
            server: _server.text,
            username: _username.text,
            password: _password.text,
          );
    if (failure == null) await widget.onEdited?.call();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = failure == null ? null : _message(failure.type);
    });
  }

  static String _message(AuthFailureType type) => switch (type) {
    AuthFailureType.invalidUrl => 'La dirección del servidor no es válida.',
    AuthFailureType.network =>
      'No se pudo conectar con el servidor. '
          'Comprueba tu conexión e inténtalo de nuevo.',
    AuthFailureType.unauthorized => 'Usuario o contraseña incorrectos.',
    AuthFailureType.expiredAccount =>
      'Esta cuenta ha caducado o está desactivada.',
    AuthFailureType.serverError =>
      'El proveedor devolvió un error. Inténtalo más tarde.',
    AuthFailureType.blockedNetwork =>
      'Este proveedor está bloqueado desde tu red actual.',
    AuthFailureType.invalidPlaylist =>
      'Esa dirección no devuelve una lista M3U válida.',
    AuthFailureType.emptyPlaylist =>
      'La lista no contiene canales ni películas reproducibles.',
    AuthFailureType.playlistTooLarge =>
      'La lista es demasiado grande para cargarla.',
    AuthFailureType.unknown => 'Se produjo un error. Inténtalo de nuevo.',
  };

  static String? _required(String? value) =>
      (value == null || value.trim().isEmpty) ? 'Obligatorio' : null;

  @override
  Widget build(BuildContext context) {
    final editing = widget.editing != null;
    return Scaffold(
      appBar: editing ? AppBar(title: const Text('Editar cuenta')) : null,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (editing)
                    const Text(
                      'Úsalo si tu proveedor ha cambiado de dirección o te ha '
                      'dado otros datos de acceso. Tu progreso, Mi lista y '
                      'tus favoritos se conservan.\n\n'
                      'Si es otro proveedor, cierra sesión y entra de nuevo: '
                      'sus títulos no coincidirían con los guardados.',
                      style: TextStyle(color: AppColors.textMuted),
                    )
                  else ...[
                    const Center(child: StreamoraLogo(size: 64)),
                    const SizedBox(height: 16),
                    Text(
                      'Streamore',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Todas tus emisiones, en un solo lugar.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: SelectorTile(
                            autofocus: true,
                            key: const Key('source-xtream'),
                            label: 'Xtream',
                            icon: Icons.dns_outlined,
                            selected: !_m3u,
                            onTap: _busy
                                ? () {}
                                : () => setState(() {
                                    _m3u = false;
                                    _error = null;
                                  }),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SelectorTile(
                            key: const Key('source-m3u'),
                            label: 'Lista M3U',
                            icon: Icons.playlist_play_outlined,
                            selected: _m3u,
                            onTap: _busy
                                ? () {}
                                : () => setState(() {
                                    _m3u = true;
                                    _error = null;
                                  }),
                          ),
                        ),
                      ],
                    ),
                  ],
                  SizedBox(height: editing ? 28 : 16),
                  if (_m3u) ...[
                    TextFormField(
                      key: const Key('playlist-url'),
                      controller: _playlistUrl,
                      focusNode: _playlistFocus,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.url],
                      decoration: const InputDecoration(
                        labelText: 'URL de la lista M3U',
                        hintText: 'https://example.com/lista.m3u',
                      ),
                      validator: _required,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('epg-url'),
                      controller: _epgUrl,
                      focusNode: _epgFocus,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.url],
                      decoration: const InputDecoration(
                        labelText: 'URL de la guía EPG (opcional)',
                        hintText: 'https://example.com/guia.xml',
                      ),
                      onFieldSubmitted: (_) => _submit(),
                    ),
                  ] else ...[
                    TextFormField(
                      key: const Key('server'),
                      controller: _server,
                      focusNode: _serverFocus,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.url],
                      decoration: const InputDecoration(
                        labelText: 'Servidor',
                        hintText: 'example.com:8080',
                      ),
                      validator: _required,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('username'),
                      controller: _username,
                      focusNode: _usernameFocus,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      decoration: const InputDecoration(labelText: 'Usuario'),
                      validator: _required,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('password'),
                      controller: _password,
                      focusNode: _passwordFocus,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Contraseña',
                      ),
                      validator: _required,
                      onFieldSubmitted: (_) => _submit(),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      key: const Key('error'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    key: const Key('login'),
                    // A focused field would open the keyboard of a television.
                    autofocus: editing,
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(editing ? 'Guardar' : 'Iniciar sesión'),
                  ),
                  if (!editing) ...[
                    const SizedBox(height: 12),
                    OutlinedButton(
                      clipBehavior: Clip.none,
                      key: const Key('demo'),
                      onPressed: _busy
                          ? null
                          : ref.read(authControllerProvider.notifier).startDemo,
                      child: const Text('Modo demo'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
