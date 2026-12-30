import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/updates/domain/app_version.dart';
import 'package:streamora/features/updates/presentation/update_providers.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/layout.dart';
import 'package:streamora/shared/widgets/logo.dart';

/// Shows which Streamore this is and how to use it on this device: the
/// keyboard on Windows, the remote on a [television] and the gestures on a
/// phone.
Future<void> showHelp(BuildContext context, {required bool television}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _HelpDialog(television: television),
    );

/// Something the user can do, with the [keys] for it or [how] in words.
class _Entry {
  const new(this.action, {this.keys = const [], this.how});

  final String action;

  /// Alternatives, each with the keys to press together.
  final List<List<String>> keys;

  final String? how;
}

class _Section {
  const new(this.title, this.entries);

  final String title;
  final List<_Entry> entries;
}

/// The two columns of the help of each device.
const List<List<_Section>> _windowsHelp = [
  [
    _Section('En la app', [
      _Entry(
        'Buscar',
        keys: [
          ['Ctrl', 'F'],
        ],
      ),
      _Entry(
        'TV en directo',
        keys: [
          ['Ctrl', '1'],
        ],
      ),
      _Entry(
        'Películas',
        keys: [
          ['Ctrl', '2'],
        ],
      ),
      _Entry(
        'Series',
        keys: [
          ['Ctrl', '3'],
        ],
      ),
      _Entry(
        'Mi lista',
        keys: [
          ['Ctrl', '4'],
        ],
      ),
      _Entry(
        'Volver atrás',
        keys: [
          ['Esc'],
          ['Alt', '←'],
        ],
      ),
      _Entry(
        'Ver esta ayuda',
        keys: [
          ['?'],
        ],
      ),
    ]),
  ],
  [
    _Section('En el reproductor', [
      _Entry(
        'Pausar o seguir',
        keys: [
          ['Espacio'],
        ],
      ),
      _Entry(
        'Retroceder o avanzar 10 s',
        keys: [
          ['←'],
          ['→'],
        ],
      ),
      _Entry(
        'Subir o bajar el volumen',
        keys: [
          ['↑'],
          ['↓'],
        ],
      ),
      _Entry(
        'Pantalla completa',
        keys: [
          ['F'],
        ],
      ),
      _Entry(
        'Siguiente episodio o canal',
        keys: [
          ['N'],
        ],
      ),
      _Entry(
        'Episodio o canal anterior',
        keys: [
          ['P'],
        ],
      ),
      _Entry(
        'Salir',
        keys: [
          ['Esc'],
        ],
      ),
    ]),
  ],
];

const List<List<_Section>> _televisionHelp = [
  [
    _Section('En directo', [
      _Entry(
        'Canal anterior o siguiente',
        keys: [
          ['←'],
          ['→'],
        ],
      ),
      _Entry(
        'Abrir la guía',
        keys: [
          ['↑'],
        ],
      ),
      _Entry(
        'Ver la lista de canales',
        keys: [
          ['↓'],
        ],
      ),
    ]),
    _Section('En películas y series', [
      _Entry(
        'Retroceder o avanzar 10 s',
        keys: [
          ['←'],
          ['→'],
        ],
      ),
      _Entry(
        'Subir o bajar el volumen',
        keys: [
          ['↑'],
          ['↓'],
        ],
      ),
    ]),
  ],
  [
    _Section('Siempre', [
      _Entry(
        'Pausar o seguir',
        keys: [
          ['OK'],
        ],
      ),
      _Entry(
        'Audio, subtítulos y más opciones',
        keys: [
          ['Menú'],
        ],
      ),
      _Entry(
        'Salir',
        keys: [
          ['Atrás'],
        ],
      ),
    ]),
  ],
];

const List<List<_Section>> _phoneHelp = [
  [
    _Section('En el reproductor', [
      _Entry(
        'Avanzar o retroceder 10 s',
        how: 'Toca dos veces a la derecha o a la izquierda.',
      ),
      _Entry('Moverte por el vídeo', how: 'Desliza el dedo hacia los lados.'),
      _Entry('Volumen', how: 'Desliza arriba o abajo en la mitad derecha.'),
      _Entry('Brillo', how: 'Desliza arriba o abajo en la mitad izquierda.'),
      _Entry(
        'Ver los botones',
        how:
            'Toca una vez. Para deslizar, espera a que se escondan o toca '
            'otra vez.',
      ),
    ]),
  ],
  [
    _Section('En la app', [
      _Entry(
        'Ventana flotante',
        how: 'Vuelve atrás o sal de la app mientras se reproduce.',
      ),
      _Entry(
        'Sincronizar con la tele o el PC',
        how:
            'Allí, abre «Sincronizar y copia» y pulsa «Mostrar el código». '
            'Escanéalo con la cámara del móvil.',
      ),
    ]),
  ],
];

/// Version and origin of the installed app.
String _edition(BuildInfo info) => [
  if (info.version case final version?) version.label,
  switch (info.channel) {
    UpdateChannel.github => 'Descargada de GitHub',
    UpdateChannel.store => 'Microsoft Store',
    UpdateChannel.test => 'Versión de prueba',
  },
].join(' · ');

class _HelpDialog extends ConsumerStatefulWidget {
  const new({required this.television});

  final bool television;

  @override
  ConsumerState<_HelpDialog> createState() => _HelpDialogState();
}

class _HelpDialogState extends ConsumerState<_HelpDialog> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    if (event is KeyDownEvent && event.character == '?') {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }
    // There is nothing to focus in the text, so the arrows scroll it.
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => 120.0,
      LogicalKeyboardKey.arrowUp => -120.0,
      _ => null,
    };
    if (step == null) return KeyEventResult.ignored;
    unawaited(
      _scroll.animateTo(
        (_scroll.offset + step).clamp(0, _scroll.position.maxScrollExtent),
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
      ),
    );
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final (name, columns) = widget.television
        ? ('Streamore TV', _televisionHelp)
        : defaultTargetPlatform == TargetPlatform.windows
        ? ('Streamore para Windows', _windowsHelp)
        : ('Streamore para Android', _phoneHelp);
    final wide = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    final titles = Theme.of(context).textTheme;
    return Focus(
      // On a television the close button takes it, so OK closes the help.
      autofocus: !widget.television,
      onKeyEvent: (_, event) => _onKey(event),
      child: Dialog(
        insetPadding: EdgeInsets.symmetric(
          horizontal: wide ? 40 : 16,
          vertical: 24,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(28, 16, 16, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                            name,
                            style: titles.titleLarge?.copyWith(
                              fontWeight: .w700,
                            ),
                          ),
                          Text(
                            _edition(ref.watch(buildInfoProvider)),
                            style: const TextStyle(color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      autofocus: widget.television,
                      tooltip: 'Cerrar',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  widget.television
                      ? 'Botones del mando'
                      : defaultTargetPlatform == TargetPlatform.windows
                      ? 'Atajos de teclado'
                      : 'Gestos y trucos',
                  style: titles.titleMedium?.copyWith(fontWeight: .w700),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _HelpColumn(columns.first)),
                            const SizedBox(width: 40),
                            Expanded(child: _HelpColumn(columns.last)),
                          ],
                        )
                      : _HelpColumn([...columns.first, ...columns.last]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HelpColumn extends StatelessWidget {
  const new(this.sections);

  final List<_Section> sections;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, section) in sections.indexed) ...[
        if (i > 0) const SizedBox(height: 16),
        Text(
          section.title,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        for (final entry in section.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: _HelpRow(entry),
          ),
      ],
    ],
  );
}

class _HelpRow extends StatelessWidget {
  const new(this.entry);

  final _Entry entry;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(entry.action),
            if (entry.how case final how?)
              Text(how, style: const TextStyle(color: AppColors.textMuted)),
          ],
        ),
      ),
      for (final (i, combination) in entry.keys.indexed) ...[
        SizedBox(width: i > 0 ? 10 : 12),
        for (final (j, key) in combination.indexed) ...[
          if (j > 0) const SizedBox(width: 4),
          _KeyCap(key),
        ],
      ],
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
