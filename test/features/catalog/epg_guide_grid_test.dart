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
  String? logoUrl,
}) {
  final channel = LiveChannel(
    id: id,
    title: title,
    categoryId: 1,
    logoUrl: logoUrl,
  );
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
  DateTime? now,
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
          now: now ?? _now,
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

  testWidgets('it opens at the current half hour, without a clock that '
      'looks like the current time', (tester) async {
    await _pump(tester);

    // 17:20: the programme over at 17:00 is left out of the window.
    expect(
      tester.getTopRight(find.text('Previa del partido')).dx,
      lessThanOrEqualTo(64),
    );
    expect(find.text('Hoy · viernes 25 dic'), findsOneWidget);
  });

  testWidgets('clearing a search that emptied the guide keeps the hour', (
    tester,
  ) async {
    final evening = DateTime(2026, 12, 25, 20, 10);
    await _pump(tester, size: const Size(1280, 800), now: evening);
    final before = tester.getTopLeft(find.text('Cine de la noche')).dx;

    // Searching a channel without guide shows the empty state, then
    // clearing the search brings the rows back.
    await _pump(
      tester,
      size: const Size(1280, 800),
      now: evening,
      rows: [_row(2, 'Canal sin guía')],
    );
    expect(find.byKey(const Key('epg-empty')), findsOneWidget);
    await _pump(tester, size: const Size(1280, 800), now: evening);

    expect(
      tester.getTopLeft(find.text('Cine de la noche')).dx,
      moreOrLessEquals(before, epsilon: 1),
    );
  });

  testWidgets('resizing the window keeps the hour on the left', (tester) async {
    final evening = DateTime(2026, 12, 25, 20, 10);
    // Minutes between the left of the timeline and the 21:00 programme.
    double minutesTo21(double width) {
      const channelWidth = 184.0;
      final pxPerMinute = ((width - channelWidth) / 180).clamp(2.0, 4.5);
      final block = find.byKey(
        Key('epg-block-1-${DateTime(2026, 12, 25, 21).millisecondsSinceEpoch}'),
      );
      return (tester.getTopLeft(block).dx - channelWidth) / pxPerMinute;
    }

    await _pump(tester, size: const Size(1280, 800), now: evening);
    expect(minutesTo21(1280), moreOrLessEquals(60, epsilon: 1));

    await _pump(tester, size: const Size(700, 800), now: evening);

    expect(minutesTo21(700), moreOrLessEquals(60, epsilon: 1));
  });

  testWidgets('now is marked over the hours, never across the titles', (
    tester,
  ) async {
    await _pump(tester);

    final marker = tester.getRect(find.byKey(const Key('epg-now-marker')));
    final block = tester.getRect(
      find.byKey(
        Key(
          'epg-block-1-'
          '${DateTime(2026, 12, 25, 17).millisecondsSinceEpoch}',
        ),
      ),
    );
    expect(marker.top, lessThan(block.top));
    // Twenty minutes into a two hour programme.
    expect((marker.center.dx - block.left) / block.width, closeTo(1 / 6, 0.02));
  });

  testWidgets('a very short programme shows a bit of its title and all of '
      'it on hover', (tester) async {
    await _pump(
      tester,
      size: const Size(1280, 800),
      rows: [
        _row(
          1,
          'Gol TV',
          programmes: [
            EpgProgramme(
              channelId: 'gol.es',
              title: 'Noticias breves',
              start: DateTime(2026, 12, 25, 17, 30),
              end: DateTime(2026, 12, 25, 17, 35),
            ),
          ],
        ),
      ],
    );

    expect(tester.getSize(find.text('Noticias breves')).width, greaterThan(12));
    expect(find.byTooltip('Noticias breves · 17:30–17:35'), findsOneWidget);
  });

  testWidgets('a programme under way keeps its title readable', (tester) async {
    await _pump(
      tester,
      rows: [
        _row(1, 'Gol TV', programmes: [_programme('Película larga', 16, 19)]),
      ],
    );

    // Started an hour before the window: its title sticks to the edge.
    final title = tester.getRect(find.text('Película larga'));
    expect(title.left, greaterThanOrEqualTo(64));
    expect(title.left, lessThan(64 + 24));
  });

  testWidgets('in portrait the name stands in for a missing logo', (
    tester,
  ) async {
    final programmes = [_programme('Partido en directo', 17, 19)];
    await _pump(
      tester,
      rows: [
        _row(1, 'Gol TV', programmes: programmes),
        _row(
          2,
          'Nova Deportes',
          programmes: programmes,
          logoUrl: 'file:///no/such/logo.png',
        ),
      ],
      settle: false,
    );
    expect(find.text('Gol TV'), findsOneWidget);
    // Still loading: no name yet, or it would flash before each logo.
    expect(find.text('Nova Deportes'), findsNothing);

    // Reading the missing file needs real time.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nova Deportes'), findsOneWidget);
    final cell = tester.getRect(find.byKey(const Key('epg-channel-2')));
    final name = tester.getRect(find.text('Nova Deportes'));
    expect(cell.expandToInclude(name), cell);
  });

  testWidgets('tonight is offered only until it starts', (tester) async {
    final tonight = find.byKey(const Key('epg-jump-tonight'));
    await _pump(tester, now: DateTime(2026, 12, 25, 20, 59));
    expect(tonight, findsOneWidget);
    await _pump(tester, now: DateTime(2026, 12, 25, 21));
    expect(tonight, findsNothing);
    expect(find.byKey(const Key('epg-jump-tomorrow')), findsOneWidget);
  });

  testWidgets('the day shares a line with the jumps when it fits', (
    tester,
  ) async {
    double gap() =>
        (tester.getCenter(find.textContaining('Hoy ·')).dy -
                tester.getCenter(find.byKey(const Key('epg-jump-now'))).dy)
            .abs();
    await _pump(tester, size: const Size(672, 412));
    expect(gap(), lessThan(2));
    await _pump(tester);
    expect(gap(), greaterThan(20));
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
