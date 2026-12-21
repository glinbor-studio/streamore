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
  test('dark palette uses a navy background and a bright blue accent', () {
    expect(AppColors.background, const Color(0xFF0A1420));
    expect(AppColors.surface, const Color(0xFF13233A));
    expect(AppColors.accent, const Color(0xFF2EA8FF));
    expect(AppColors.onAccent, const Color(0xFFFFFFFF));
    expect(AppColors.background.computeLuminance(), lessThan(0.02));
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

  test('text on the filled accent reaches WCAG AA (4.5:1)', () {
    expect(
      _contrast(AppColors.onAccent, AppColors.accentFill),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('filled accent stays visible against the surface (3:1)', () {
    expect(
      _contrast(AppColors.accentFill, AppColors.surface),
      greaterThanOrEqualTo(3),
    );
  });

  test('filled buttons use the filled accent, chips the selector tint', () {
    final theme = AppTheme.dark();
    final button = theme.filledButtonTheme.style!.backgroundColor!;
    expect(button.resolve(<WidgetState>{}), AppColors.accentFill);
    expect(
      theme.chipTheme.selectedColor,
      AppColors.accent.withValues(alpha: 0.18),
    );
    expect(theme.chipTheme.backgroundColor, AppColors.surfaceHigh);
  });

  test('dialogs and popup menus share the navy surface of the sheets', () {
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
      expect(value?.color, AppColors.text, reason: '$key ring color');
    }
    expect(chip.resolve(idle)?.color, AppColors.text.withValues(alpha: 0.08));
    expect(
      chip.resolve(<WidgetState>{WidgetState.selected})?.color,
      AppColors.accent,
    );
  });
}
