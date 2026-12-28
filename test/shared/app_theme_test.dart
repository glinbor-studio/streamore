import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';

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
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.medium),
    );
    for (final style in [
      theme.filledButtonTheme.style!,
      theme.outlinedButtonTheme.style!,
      theme.textButtonTheme.style!,
      theme.iconButtonTheme.style!,
    ]) {
      expect(style.shape!.resolve(<WidgetState>{}), shape);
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

  test('focused buttons, chips and icon buttons get a 2 px ring', () {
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
      expect(value?.width, 2, reason: '$key ring width');
      // A white ring would disappear on the white filled button.
      expect(
        value?.color,
        key == 'filled' ? AppColors.accent : AppColors.text,
        reason: '$key ring color',
      );
    }
    expect(chip.resolve(idle)?.color, AppColors.text.withValues(alpha: 0.08));
    expect(
      chip.resolve(<WidgetState>{WidgetState.selected})?.color,
      AppColors.fill,
    );
  });
}
