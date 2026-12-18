import 'package:material_ui/material_ui.dart';

/// Visual identity of Streamore: near-black surfaces with a deep blue accent.
abstract final class AppColors {
  /// App background.
  static const background = Color(0xFF05070C);

  /// Raised surfaces (cards, bars).
  static const surface = Color(0xFF0D1420);

  /// Higher surfaces (chips, inputs).
  static const surfaceHigh = Color(0xFF172438);

  /// Brand accent.
  static const accent = Color(0xFF3F7FD1);

  /// Accent used as a fill behind [onAccent] text (buttons, selected chips).
  ///
  /// Darker than [accent] so white text reaches 4.5:1; [accent] stays for
  /// icons, bars and text drawn on dark surfaces.
  static const accentFill = Color(0xFF2F6BC0);

  /// Text drawn on top of the accent.
  static const onAccent = Color(0xFFFFFFFF);

  /// Primary text.
  static const text = Color(0xFFF2F6FC);

  /// Secondary text.
  static const textMuted = Color(0xFF9AA9C0);

  /// Semantic red used only for the LIVE badge.
  static const live = Color(0xFFFF4D5E);

  /// Gold used only for the favourite star.
  static const favorite = Color(0xFFFFC94D);
}

/// Builds the app [ThemeData].
abstract final class AppTheme {
  /// Ring shown on a focused button or chip. White stays visible on both the
  /// blue fills and the dark surfaces.
  static const _ring = BorderSide(color: AppColors.text, width: 2);

  /// The only theme: dark by design.
  static ThemeData dark() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.accent,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.accent,
          onPrimary: AppColors.onAccent,
          surface: AppColors.surface,
          onSurface: AppColors.text,
        );
    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.background,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.text,
        displayColor: AppColors.text,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style:
            FilledButton.styleFrom(
              backgroundColor: AppColors.accentFill,
              foregroundColor: AppColors.onAccent,
              minimumSize: const Size(48, 48),
              shape: const StadiumBorder(),
              textStyle: base.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ).copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.focused) ? _ring : null,
              ),
            ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style:
            OutlinedButton.styleFrom(
              foregroundColor: AppColors.text,
              minimumSize: const Size(48, 48),
              shape: const StadiumBorder(),
              textStyle: base.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ).copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.focused)
                    ? _ring
                    : const BorderSide(
                        color: AppColors.surfaceHigh,
                        width: 1.5,
                      ),
              ),
            ),
      ),
      textButtonTheme: TextButtonThemeData(
        style:
            TextButton.styleFrom(
              foregroundColor: AppColors.text,
              minimumSize: const Size(48, 48),
              shape: const StadiumBorder(),
              textStyle: base.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ).copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.focused) ? _ring : null,
              ),
            ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          side: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.focused) ? _ring : null,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.accentFill,
        labelStyle: base.textTheme.labelLarge?.copyWith(color: AppColors.text),
        secondaryLabelStyle: base.textTheme.labelLarge?.copyWith(
          color: AppColors.onAccent,
          fontWeight: FontWeight.w700,
        ),
        side: WidgetStateBorderSide.resolveWith(
          (states) =>
              states.contains(WidgetState.focused) ? _ring : BorderSide.none,
        ),
        shape: const StadiumBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: const PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.accent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceHigh,
        contentTextStyle: const TextStyle(color: AppColors.text),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
