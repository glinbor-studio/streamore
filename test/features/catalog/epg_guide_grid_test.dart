import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/epg_guide_grid.dart';
import 'package:streamora/shared/theme/app_theme.dart';

final _now = DateTime(2026, 12, 25, 17, 20);

EpgProgramme _programme(String title, int startHour, int endHour) =>
    EpgProgramme(
      channelId: 'gol.es',
      title: title,
      start: DateTime(2026, 12, 25, startHour),
      end: DateTime(2026, 12, 25, endHour),
      description: 'Descripción de $title.',
    );

EpgGuideRow _row(
  int id,
  String title, {
  List<EpgProgramme> programmes = const [],
}) {
  final channel = LiveChannel(id: id, title: title, categoryId: 1);
  return (
    group: CopyGroup([channel]),
    channel: channel,
    programmes: programmes,
  );
}

List<EpgGuideRow> _rows() => [
  _row(
    1,
    'Gol TV',
    programmes: [
      _programme('Previa del partido', 16, 17),
      _programme('Partido en directo', 17, 19),
      _programme('Resumen de la jornada', 19, 20),
      _programme('Cine de la noche', 21, 23),
    ],
  ),
  _row(2, 'Canal sin guía'),
];

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(411, 800),
  List<EpgGuideRow>? rows,
  bool guideLoaded = true,
  void Function(EpgGuideRow row)? onWatch,
  VoidCallback? onBackToChannels,
  bool settle = true,
  bool Function(EpgGuideRow row, EpgProgramme programme)? isReminded,
  void Function(EpgGuideRow row, EpgProgramme programme)? onToggleReminder,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(
        body: EpgGuideGrid(
          rows: rows ?? _rows(),
          now: _now,
          guideLoaded: guideLoaded,
          onWatch: onWatch ?? (_) {},
          onBackToChannels: onBackToChannels ?? () {},
          isReminded: isReminded,
          onToggleReminder: onToggleReminder,
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Object? _focusedKey() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  Object? key;
  void consider(Key? candidate) {
    if (key == null &&
        candidate is ValueKey<String> &&
        candidate != const Key('focus-ring') &&
        candidate != const Key('hover-glow')) {
      key = candidate;
    }
  }

  consider(context.widget.key);
  context.visitAncestorElements((element) {
    consider(element.widget.key);
    return key == null;
  });
  return key;
}

void main() {
  testWidgets('the grid shows programmes, jumps and the no-guide row', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text('Partido en directo'), findsOneWidget);
    expect(find.text('Sin guía'), findsOneWidget);
    expect(find.byKey(const Key('epg-jump-now')), findsOneWidget);
    expect(find.byKey(const Key('epg-jump-tonight')), findsOneWidget);
    expect(find.byKey(const Key('epg-jump-tomorrow')), findsOneWidget);
    expect(find.textContaining('Hoy'), findsWidgets);
  });

  testWidgets('tapping the current programme plays the channel', (
    tester,
  ) async {
    EpgGuideRow? watched;
    await _pump(tester, onWatch: (row) => watched = row);

    await tester.tap(find.text('Partido en directo'));
    await tester.pumpAndSettle();

    expect(watched?.channel.title, 'Gol TV');
  });

  testWidgets('tapping a future programme opens its detail', (tester) async {
    EpgGuideRow? watched;
    await _pump(
      tester,
      size: const Size(1280, 800),
      onWatch: (row) => watched = row,
    );

    await tester.tap(find.text('Resumen de la jornada'));
    await tester.pumpAndSettle();

    expect(find.text('Descripción de Resumen de la jornada.'), findsOneWidget);
    expect(find.textContaining('19:00–20:00'), findsWidgets);
    expect(watched, isNull);

    await tester.tap(find.byKey(const Key('epg-detail-watch')));
    await tester.pumpAndSettle();
    expect(watched?.channel.title, 'Gol TV');
  });

  testWidgets('a future programme offers a reminder from its detail', (
    tester,
  ) async {
    EpgProgramme? toggled;
    await _pump(
      tester,
      size: const Size(1280, 800),
      onToggleReminder: (_, programme) => toggled = programme,
    );

    await tester.tap(find.text('Resumen de la jornada'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recordar'));
    await tester.pumpAndSettle();
    expect(toggled?.title, 'Resumen de la jornada');
  });

  testWidgets('a reminded programme shows its bell and offers removing it', (
    tester,
  ) async {
    await _pump(
      tester,
      size: const Size(1280, 800),
      isReminded: (_, programme) => programme.title == 'Resumen de la jornada',
      onToggleReminder: (_, _) {},
    );
    expect(find.byIcon(Icons.notifications_active), findsOneWidget);

    await tester.tap(find.text('Resumen de la jornada'));
    await tester.pumpAndSettle();
    expect(find.text('Quitar recordatorio'), findsOneWidget);
  });

  testWidgets('a channel without guide still plays from its row', (
    tester,
  ) async {
    EpgGuideRow? watched;
    await _pump(tester, onWatch: (row) => watched = row);

    await tester.tap(find.text('Sin guía'));
    await tester.pumpAndSettle();

    expect(watched?.channel.title, 'Canal sin guía');
  });

  testWidgets('no guide at all shows the empty state with a way back', (
    tester,
  ) async {
    var back = false;
    await _pump(
      tester,
      rows: [_row(1, 'Gol TV'), _row(2, 'Otro canal')],
      onBackToChannels: () => back = true,
    );

    expect(
      find.text('Tu proveedor no trae guía para estos canales.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Ver canales'));
    expect(back, isTrue);
  });

  testWidgets('while the guide loads it says so instead of empty', (
    tester,
  ) async {
    await _pump(
      tester,
      rows: [_row(1, 'Gol TV')],
      guideLoaded: false,
      settle: false,
    );

    expect(find.text('Cargando guía…'), findsOneWidget);
    expect(
      find.text('Tu proveedor no trae guía para estos canales.'),
      findsNothing,
    );
  });

  testWidgets('the tonight jump moves the window to the evening', (
    tester,
  ) async {
    await _pump(tester, size: const Size(1280, 800));

    await tester.tap(find.byKey(const Key('epg-jump-tonight')));
    await tester.pumpAndSettle();

    expect(find.text('Cine de la noche'), findsOneWidget);
    expect(find.textContaining('21:00'), findsWidgets);
  });

  testWidgets('arrows walk programmes and channels without trapping', (
    tester,
  ) async {
    await _pump(tester, size: const Size(1280, 800));

    await tester.tap(find.byKey(const Key('epg-jump-now')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    final first = _focusedKey();
    expect(first, isNotNull);
    expect(first.toString(), contains('epg-'));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(_focusedKey(), isNot(first));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(_focusedKey().toString(), contains('epg-'));

    // Back up and left again: focus is never trapped in the grid.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(_focusedKey(), isNotNull);
  });
}
