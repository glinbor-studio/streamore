import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/selector_tile.dart';

/// WCAG 2.x contrast ratio between two opaque colors.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('surfaces are neutral, so the colour comes from the artwork', () {
    for (final color in [
      AppColors.background,
      AppColors.surface,
      AppColors.surfaceHigh,
    ]) {
      expect(HSVColor.fromColor(color).saturation, lessThan(0.15));
    }
    expect(AppColors.background.computeLuminance(), lessThan(0.005));
    expect(
      AppColors.accent.computeLuminance(),
      lessThan(AppColors.text.computeLuminance()),
    );
  });

  test('the accent and muted text read well on the background (4.5:1)', () {
    expect(
      _contrast(AppColors.accent, AppColors.background),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(AppColors.textMuted, AppColors.surfaceHigh),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('text on the solid fill reaches WCAG AA (4.5:1)', () {
    expect(
      _contrast(AppColors.onFill, AppColors.fill),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('button outlines are visible on every surface they sit on (3:1)', () {
    expect(
      _contrast(AppColors.outline, AppColors.background),
      greaterThanOrEqualTo(3),
    );
    expect(
      _contrast(AppColors.outline, AppColors.surface),
      greaterThanOrEqualTo(3),
    );
    final outlined = AppTheme.dark().outlinedButtonTheme.style!.side!;
    expect(outlined.resolve(<WidgetState>{})?.color, AppColors.outline);
  });

  test('filled buttons and selected chips share the solid fill', () {
    final theme = AppTheme.dark();
    final button = theme.filledButtonTheme.style!;
    expect(button.backgroundColor!.resolve(<WidgetState>{}), AppColors.fill);
    expect(button.foregroundColor!.resolve(<WidgetState>{}), AppColors.onFill);
    expect(theme.chipTheme.selectedColor, AppColors.fill);
    expect(theme.chipTheme.secondaryLabelStyle?.color, AppColors.onFill);
    expect(theme.chipTheme.backgroundColor, AppColors.surfaceHigh);
  });

  test('buttons share one squared shape and the text uses Archivo', () {
    final theme = AppTheme.dark();
    for (final style in [
      theme.filledButtonTheme.style!,
      theme.outlinedButtonTheme.style!,
      theme.textButtonTheme.style!,
      theme.iconButtonTheme.style!,
    ]) {
      final shape = style.shape!.resolve(<WidgetState>{});
      expect(
        (shape! as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(AppRadii.medium),
      );
    }
    expect(theme.textTheme.bodyMedium?.fontFamily, 'Archivo');
  });

  test('dialogs and popup menus share the surface of the sheets', () {
    final theme = AppTheme.dark();
    expect(theme.dialogTheme.backgroundColor, AppColors.surface);
    expect(theme.dialogTheme.surfaceTintColor, Colors.transparent);
    expect(theme.popupMenuTheme.color, AppColors.surface);
    expect(theme.popupMenuTheme.surfaceTintColor, Colors.transparent);
    expect(theme.bottomSheetTheme.backgroundColor, AppColors.surface);
    expect(theme.bottomSheetTheme.surfaceTintColor, Colors.transparent);
  });

  test('focused buttons, chips and icon buttons get a 3 px ring', () {
    // Covers filled, outlined, text and icon buttons, and chips.
    final theme = AppTheme.dark();
    final focused = <WidgetState>{WidgetState.focused};
    final idle = <WidgetState>{};

    final chip = theme.chipTheme.side! as WidgetStateProperty<BorderSide?>;
    final sides = <String, BorderSide?>{
      'filled': theme.filledButtonTheme.style!.side!.resolve(focused),
      'outlined': theme.outlinedButtonTheme.style!.side!.resolve(focused),
      'icon': theme.iconButtonTheme.style!.side!.resolve(focused),
      'text': theme.textButtonTheme.style!.side!.resolve(focused),
      'chip': chip.resolve(focused),
    };

    for (final MapEntry(:key, :value) in sides.entries) {
      expect(value?.width, 3, reason: '$key ring width');
      expect(value?.color, AppColors.text, reason: '$key ring color');
    }
    expect(chip.resolve(idle)?.color, AppColors.text.withValues(alpha: 0.08));
    expect(
      chip.resolve(<WidgetState>{WidgetState.selected})?.color,
      AppColors.fill,
    );
  });

  testWidgets('the ring of a white element is set apart by a dark line', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Material(
          child: Column(
            children: [
              FilledButton(
                autofocus: true,
                onPressed: () {},
                child: const Text('Reproducir'),
              ),
              ChoiceChip(
                label: const Text('Temporada 1'),
                selected: true,
                onSelected: (_) {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    PaintPattern ring([PaintPattern? before]) => (before ?? paints)
      ..rrect(color: AppColors.background, strokeWidth: AppFocus.gapWidth)
      ..rrect(color: AppColors.text, strokeWidth: AppFocus.ringWidth);
    expect(find.byType(FilledButton), ring());
    expect(find.byType(ChoiceChip), isNot(ring(paints..rrect())));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.byType(FilledButton), isNot(ring()));
    // The chip paints its own fill first.
    expect(find.byType(ChoiceChip), ring(paints..rrect()));
  });

  test('the focused text field gets the ring only without a pointer', () {
    BorderSide side({required bool ring}) =>
        AppTheme.dark(focusRingVisible: ring)
            .inputDecorationTheme
            .focusedBorder!
            .borderSide;
    expect(side(ring: true).color, AppColors.text);
    expect(side(ring: true).width, 3);
    expect(side(ring: false).color, AppColors.accent);
  });

  testWidgets('the main button glows with the remote focus', (tester) async {
    Future<void> pump({required bool ring}) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(focusRingVisible: ring),
        home: Center(
          child: FilledButton(
            autofocus: true,
            onPressed: () {},
            child: const Text('Reproducir'),
          ),
        ),
      ),
    );
    final glow = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is FocusGlowPainter,
    );

    await pump(ring: true);
    await tester.pumpAndSettle();
    expect(glow, findsOneWidget);

    await pump(ring: false);
    await tester.pumpAndSettle();
    expect(glow, findsNothing);
  });

  testWidgets('screen and dialog titles look like sheet titles', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          appBar: AppBar(title: const Text('Pantalla')),
          body: const Column(
            children: [
              SelectorSheetHeader(title: 'Panel'),
              AlertDialog(title: Text('Ventana')),
            ],
          ),
        ),
      ),
    );

    TextStyle styleOf(String text) =>
        tester.renderObject<RenderParagraph>(find.text(text)).text.style!;
    final sheet = styleOf('Panel');
    for (final title in ['Pantalla', 'Ventana']) {
      final style = styleOf(title);
      expect(style.fontWeight, sheet.fontWeight);
      expect(style.fontSize, sheet.fontSize);
      expect(style.fontFamily, sheet.fontFamily);
      expect(style.color, sheet.color);
    }
  });

  test('generated artwork is varied and its text reads well (4.5:1)', () {
    expect(AppColors.artwork.length, greaterThanOrEqualTo(10));
    final hues = <int>{};
    for (final (top, bottom) in AppColors.artwork) {
      hues.add(HSLColor.fromColor(top).hue ~/ 20);
      expect(_contrast(AppColors.text, top), greaterThanOrEqualTo(4.5));
      expect(_contrast(AppColors.text, bottom), greaterThanOrEqualTo(4.5));
      // The channel icon is drawn at 70 %.
      expect(
        _contrast(
          Color.alphaBlend(AppColors.text.withValues(alpha: 0.7), top),
          top,
        ),
        greaterThanOrEqualTo(3),
      );
      // Lighter than the background, so the card has a shape.
      expect(_contrast(top, AppColors.background), greaterThanOrEqualTo(3));
    }
    expect(hues.length, greaterThanOrEqualTo(8));
  });

  testWidgets('a filled field keeps its floating label inside the box', (
    tester,
  ) async {
    // The border is invisible, so a label on its top edge, as an
    // outline field draws it, looked like it overlapped the field.
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(40),
            child: TextField(
              controller: TextEditingController(text: 'usuario'),
              decoration: const InputDecoration(labelText: 'Usuario'),
            ),
          ),
        ),
      ),
    );

    final field = tester.getRect(find.byType(InputDecorator));
    final label = tester.getRect(find.text('Usuario'));
    expect(label.top, greaterThanOrEqualTo(field.top + 4));
    expect(tester.getRect(find.text('usuario')).top, greaterThan(label.bottom));
  });
}
