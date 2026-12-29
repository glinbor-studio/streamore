import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/artwork.dart';

void main() {
  testWidgets('a long word is not split on a phone poster', (tester) async {
    await tester.runAsync(() async {
      final bytes = File('assets/fonts/Archivo-ExtraBold.ttf')
          .readAsBytesSync();
      final loader = FontLoader('Archivo')
        ..addFont(Future.syncValue(ByteData.sublistView(bytes)));
      await loader.load();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Scaffold(
          body: Center(
            child: SizedBox(
              width: 112,
              height: 168,
              child: Artwork(title: 'Puerto de medianoche'),
            ),
          ),
        ),
      ),
    );

    final text = tester.renderObject<RenderBox>(
      find.text('Puerto de medianoche'),
    );
    // Two lines: «Puerto de» and «medianoche».
    expect(text.size.height, lessThan(45));
  });

  testWidgets('artwork being downloaded is neutral and names the title', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Scaffold(
          body: SizedBox(
            width: 112,
            height: 168,
            child: Artwork(
              title: 'Sintel',
              imageUrl: 'https://example.test/poster.jpg',
            ),
          ),
        ),
      ),
    );

    final box = tester.widget<ColoredBox>(
      find
          .ancestor(of: find.text('Sintel'), matching: find.byType(ColoredBox))
          .first,
    );
    expect(box.color, AppColors.surface);
  });

  testWidgets('channels without a logo do not look alike', (tester) async {
    Future<List<Color>> colorsOf(String title) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox.square(
            dimension: 100,
            child: Artwork(title: title, showTitle: false),
          ),
        ),
      );
      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(Artwork),
          matching: find.byType(DecoratedBox),
        ),
      );
      final gradient = (box.decoration as BoxDecoration).gradient!;
      return gradient.colors;
    }

    final seen = <Color>{};
    for (var i = 1; i <= 8; i++) {
      seen.add((await colorsOf('Canal $i')).first);
    }
    expect(seen, hasLength(8));
    // Always the same colour for the same channel.
    expect(await colorsOf('Canal 1'), await colorsOf('Canal 1'));
  });

  testWidgets('loading artwork is a neutral block', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Skeletonizer(
          child: SizedBox(
            width: 112,
            height: 168,
            child: Artwork(title: 'Cargando título'),
          ),
        ),
      ),
    );

    final box = tester.widget<ColoredBox>(
      find.descendant(
        of: find.byType(Artwork),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(box.color, AppColors.surface);
    expect(find.text('Cargando título'), findsNothing);
  });
}
