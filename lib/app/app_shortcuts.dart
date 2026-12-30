import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/updates/domain/app_version.dart';
import 'package:streamora/features/updates/presentation/update_providers.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/logo.dart';

/// Whether the keyboard focus is in a text field.
bool isTyping() =>
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<EditableTextState>() !=
    null;

const List<LogicalKeyboardKey> _sectionKeys = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
];

/// Keyboard shortcuts of the home screen on Windows.
///
/// They only work with [child] on top, so dialogs and the player keep their
/// own keys.
class AppShortcuts extends StatelessWidget {
  /// Creates the shortcuts.
  const new({
    required this.onSection,
    required this.onSearch,
    required this.child,
    super.key,
  });

  /// Opens the section with this index.
  final ValueChanged<int> onSection;

  /// Moves to the search of the section; false when it has none.
  final bool Function() onSearch;

  /// The home screen.
  final Widget child;

  KeyEventResult _onKey(BuildContext context, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    // AltGr arrives as Control and Alt together, and it types characters.
    if (keyboard.isControlPressed && !keyboard.isAltPressed) {
      if (event.logicalKey == LogicalKeyboardKey.keyF) {
        return onSearch() ? KeyEventResult.handled : KeyEventResult.ignored;
      }
      final section = _sectionKeys.indexOf(event.logicalKey);
      if (section < 0 || isTyping()) return KeyEventResult.ignored;
      onSection(section);
      return KeyEventResult.handled;
    }
    if (event.character != '?' || isTyping()) return KeyEventResult.ignored;
    unawaited(showWindowsHelp(context));
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.windows) return child;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, event) => _onKey(context, event),
      child: child,
    );
  }
}

typedef _Shortcut = ({String action, List<List<String>> keys});

const List<_Shortcut> _appShortcuts = [
  (
    action: 'Buscar',
    keys: [
      ['Ctrl', 'F'],
    ],
  ),
  (
    action: 'TV en directo',
    keys: [
      ['Ctrl', '1'],
    ],
  ),
  (
    action: 'Películas',
    keys: [
      ['Ctrl', '2'],
    ],
  ),
  (
    action: 'Series',
    keys: [
      ['Ctrl', '3'],
    ],
  ),
  (
    action: 'Mi lista',
    keys: [
      ['Ctrl', '4'],
    ],
  ),
  (
    action: 'Volver atrás',
    keys: [
      ['Esc'],
      ['Alt', '←'],
    ],
  ),
  (
    action: 'Ver esta ayuda',
    keys: [
      ['?'],
    ],
  ),
];

const List<_Shortcut> _playerShortcuts = [
  (
    action: 'Pausar o seguir',
    keys: [
      ['Espacio'],
    ],
  ),
  (
    action: 'Retroceder o avanzar 10 s',
    keys: [
      ['←'],
      ['→'],
    ],
  ),
  (
    action: 'Subir o bajar el volumen',
    keys: [
      ['↑'],
      ['↓'],
    ],
  ),
  (
    action: 'Pantalla completa',
    keys: [
      ['F'],
    ],
  ),
  (
    action: 'Siguiente episodio o canal',
    keys: [
      ['N'],
    ],
  ),
  (
    action: 'Episodio o canal anterior',
    keys: [
      ['P'],
    ],
  ),
  (
    action: 'Salir',
    keys: [
      ['Esc'],
    ],
  ),
];

/// Shows which Streamore this is and its keyboard shortcuts; `?` and Escape
/// close it.
Future<void> showWindowsHelp(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => Focus(
    autofocus: true,
    onKeyEvent: (_, event) {
      if (event is! KeyDownEvent || event.character != '?') {
        return KeyEventResult.ignored;
      }
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    },
    child: const _WindowsHelp(),
  ),
);

/// Version and origin of the installed app.
String _edition(BuildInfo info) => [
  if (info.version case final version?) version.label,
  switch (info.channel) {
    UpdateChannel.github => 'Descargada de GitHub',
    UpdateChannel.store => 'Microsoft Store',
    UpdateChannel.test => 'Versión de prueba',
  },
].join(' · ');

class _WindowsHelp extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Dialog(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 780),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 16, 16, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const StreamoraLogo(size: 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Streamore para Windows',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: .w700),
                      ),
                      Text(
                        _edition(ref.watch(buildInfoProvider)),
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Atajos de teclado',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: .w700),
              ),
            ),
            const SizedBox(height: 12),
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _Group(title: 'En la app', shortcuts: _appShortcuts),
                  ),
                  SizedBox(width: 40),
                  Expanded(
                    child: _Group(
                      title: 'En el reproductor',
                      shortcuts: _playerShortcuts,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Group extends StatelessWidget {
  const new({required this.title, required this.shortcuts});

  final String title;
  final List<_Shortcut> shortcuts;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(
          color: AppColors.textMuted,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      for (final shortcut in shortcuts)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(child: Text(shortcut.action)),
              const SizedBox(width: 12),
              for (final (i, combination) in shortcut.keys.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                for (final (j, key) in combination.indexed) ...[
                  if (j > 0) const SizedBox(width: 4),
                  _KeyCap(key),
                ],
              ],
            ],
          ),
        ),
    ],
  );
}

class _KeyCap extends StatelessWidget {
  const new(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 30, minHeight: 28),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: AppColors.surfaceHigh,
      borderRadius: BorderRadius.circular(AppRadii.small),
      border: Border.all(color: AppColors.outline),
    ),
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    ),
  );
}
