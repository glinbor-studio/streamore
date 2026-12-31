import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/nav.dart';

const _items = [
  NavItem(
    id: 'movies',
    label: 'Películas',
    icon: Icons.movie_outlined,
    selectedIcon: Icons.movie,
  ),
  NavItem(
    id: 'series',
    label: 'Series',
    icon: Icons.tv_outlined,
    selectedIcon: Icons.tv,
  ),
];

/// WCAG 2.x contrast ratio between two opaque colors.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  testWidgets('the collapsed rail splits no word of its labels', (
    tester,
  ) async {
    // The test font is wider than the real one.
    await tester.runAsync(() async {
      for (final weight in ['Medium', 'Bold']) {
        final bytes = File('assets/fonts/Archivo-$weight.ttf')
            .readAsBytesSync();
        final loader = FontLoader('Archivo')
          ..addFont(Future.syncValue(ByteData.sublistView(bytes)));
        await loader.load();
      }
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Row(
            children: [
              IconRail(
                items: _items,
                selectedIndex: 0,
                onSelected: (_) {},
                onLogout: () {},
                onHelp: () {},
                onUpdates: () {},
                onEditAccount: () {},
                onBackup: () {},
              ),
            ],
          ),
        ),
      ),
    );

    for (final (label, words) in [
      ('Películas', ['Películas']),
      ('Actualizaciones', ['Actualizaciones']),
      ('Editar cuenta', ['Editar', 'cuenta']),
      ('Sincronizar y copia', ['Sincronizar', 'copia']),
      ('Cerrar sesión', ['Cerrar', 'sesión']),
    ]) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
      for (final word in words) {
        final start = label.indexOf(word);
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: start + word.length),
        );
        expect(boxes.map((box) => box.top).toSet(), hasLength(1), reason: word);
      }
    }
  });

  testWidgets('selected nav label is readable on its pill (4.5:1)', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          bottomNavigationBar: FloatingPillNavBar(
            items: _items,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ),
      ),
    );

    final label = tester.widget<Text>(find.text('Películas'));
    final box = tester.widget<DecoratedBox>(find.byKey(const Key('nav-pill')));
    final pill = (box.decoration as BoxDecoration).color!;

    expect(_contrast(label.style!.color!, pill), greaterThanOrEqualTo(4.5));
  });

  testWidgets('the phone bar names every destination in equal slots', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          bottomNavigationBar: FloatingPillNavBar(
            items: _items,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Películas'), findsOneWidget);
    expect(find.text('Series'), findsOneWidget);
    final movies = tester.getSize(find.byKey(const Key('nav-movies')));
    final series = tester.getSize(find.byKey(const Key('nav-series')));
    expect(movies.width, series.width);
    expect(movies.height, greaterThanOrEqualTo(48));
  });

  testWidgets('the phone bar pill slides to the chosen destination', (
    tester,
  ) async {
    var index = 0;
    late StateSetter setState;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: StatefulBuilder(
          builder: (context, set) {
            setState = set;
            return Scaffold(
              bottomNavigationBar: FloatingPillNavBar(
                items: _items,
                selectedIndex: index,
                onSelected: (i) => set(() => index = i),
              ),
            );
          },
        ),
      ),
    );

    double pillX() => tester.getCenter(find.byKey(const Key('nav-pill'))).dx;
    double itemX(String id) => tester.getCenter(find.byKey(Key('nav-$id'))).dx;

    expect(pillX(), closeTo(itemX('movies'), 1));

    await tester.tap(find.byKey(const Key('nav-series')));
    await tester.pump(const Duration(milliseconds: 50));
    // Still on its way: it slides rather than jumping.
    expect(pillX(), lessThan(itemX('series') - 1));
    await tester.pumpAndSettle();
    expect(pillX(), closeTo(itemX('series'), 1));
    expect(index, 1);
    setState(() {});
  });

  for (final extended in [true, false]) {
    final mode = extended ? 'extended' : 'compact';

    testWidgets('$mode rail names every destination without hovering', (
      tester,
    ) async {
      var selected = -1;
      var loggedOut = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Row(
              children: [
                IconRail(
                  items: _items,
                  selectedIndex: 0,
                  extended: extended,
                  onSelected: (i) => selected = i,
                  onLogout: () => loggedOut = true,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Películas'), findsOneWidget);
      expect(find.text('Series'), findsOneWidget);
      expect(find.text('Cerrar sesión'), findsOneWidget);
      expect(find.text('Streamore'), extended ? findsOneWidget : findsNothing);
      for (final key in ['nav-movies', 'nav-series', 'logout']) {
        expect(
          tester.getSize(find.byKey(Key(key))).height,
          greaterThanOrEqualTo(48),
          reason: key,
        );
      }

      await tester.tap(find.byKey(const Key('nav-series')));
      expect(selected, 1);
      await tester.tap(find.byKey(const Key('logout')));
      expect(loggedOut, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  for (final extended in [false, true]) {
    testWidgets('the rail sign out is neutral (extended: $extended)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Row(
              children: [
                IconRail(
                  items: _items,
                  selectedIndex: 0,
                  extended: extended,
                  onSelected: (_) {},
                  onLogout: () {},
                ),
              ],
            ),
          ),
        ),
      );

      final icon = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(const Key('logout')),
          matching: find.byType(Icon),
        ),
      );
      final label = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('logout')),
          matching: find.text('Cerrar sesión'),
        ),
      );
      expect(icon.color, AppColors.textMuted);
      expect(label.style?.color, AppColors.textMuted);
    });
  }

  testWidgets('a rail on a short landscape phone fits without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Row(
            children: [
              IconRail(
                items: [
                  ..._items,
                  for (final id in ['live', 'library'])
                    NavItem(
                      id: id,
                      label: id,
                      icon: Icons.tv,
                      selectedIcon: Icons.tv,
                    ),
                ],
                selectedIndex: 0,
                extended: true,
                onSelected: (_) {},
                onLogout: () {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.byKey(const Key('logout')),
      50,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('logout')).hitTestable(), findsOneWidget);
  });

  testWidgets('extended rail is wider than the compact one', (tester) async {
    Future<double> widthOf({required bool extended}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Row(
              children: [
                IconRail(
                  items: _items,
                  selectedIndex: 0,
                  extended: extended,
                  onSelected: (_) {},
                  onLogout: () {},
                ),
              ],
            ),
          ),
        ),
      );
      return tester.getSize(find.byType(IconRail)).width;
    }

    expect(await widthOf(extended: true), greaterThan(180));
    expect(await widthOf(extended: false), lessThan(100));
  });
}
