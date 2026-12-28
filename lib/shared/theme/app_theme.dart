import 'package:material_ui/material_ui.dart';

/// Visual identity of Streamore: near-black neutral surfaces, so the colour
/// comes from the artwork, with a white fill and a blue accent.
abstract final class AppColors {
  /// App background.
  static const background = Color(0xFF0A0A0B);

  /// Raised surfaces (cards, bars).
  static const surface = Color(0xFF26262B);

  /// Higher surfaces (chips, inputs).
  static const surfaceHigh = Color(0xFF3C3C43);

  /// Border of the outlined buttons, 3:1 or more on background and surface.
  static const outline = Color(0xFF77777F);

  /// Brand accent, for progress, links and status icons.
  static const accent = Color(0xFF3DAEFF);

  /// Solid fill of the main button and of whatever is selected.
  static const fill = Color(0xFFF7F7F8);

  /// Text and icons drawn on top of [fill].
  static const Color onFill = background;

  /// Tint of a selected row in a list, under a [fill] border.
  static const selectedTint = Color(0x24F7F7F8);

  /// Primary text.
  static const text = Color(0xFFF7F7F8);

  /// Secondary text.
  static const textMuted = Color(0xFFB4B4BB);

  /// Semantic red used only for the LIVE badge.
  static const live = Color(0xFFFF5A5F);

  /// Gold used only for the favourite star.
  static const favorite = Color(0xFFFFC94D);
}

/// Corner radii, from the smallest element to the largest.
abstract final class AppRadii {
  /// Artwork and badges.
  static const small = 6.0;

  /// Buttons, cards, inputs and rows.
  static const medium = 8.0;

  /// Floating containers: navigation bar, dialogs and sheets.
  static const large = 14.0;
}

/// Builds the app [ThemeData].
abstract final class AppTheme {
  /// Ring shown on a focused button or chip.
  static const _ring = BorderSide(color: AppColors.text, width: 2);

  /// Ring of the filled button, where a white one would disappear.
  static const _fillRing = BorderSide(color: AppColors.accent, width: 2);

  static final OutlinedBorder _shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadii.medium),
  );

  /// The only theme: dark by design.
  ///
  /// With [focusRingVisible] off (touch or mouse navigation) focused
  /// buttons and chips draw no ring; see `FocusVisibility`.
  static ThemeData dark({bool focusRingVisible = true}) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.accent,
          brightness: Brightness.dark,
          // The default variant tints every container with blue.
          dynamicSchemeVariant: DynamicSchemeVariant.neutral,
        ).copyWith(
          primary: AppColors.accent,
          onPrimary: AppColors.onFill,
          surface: AppColors.surface,
          onSurface: AppColors.text,
          outline: AppColors.outline,
        );
    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      fontFamily: 'Archivo',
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
              backgroundColor: AppColors.fill,
              foregroundColor: AppColors.onFill,
              minimumSize: const Size(48, 48),
              shape: _shape,
              textStyle: base.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ).copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) =>
                    focusRingVisible && states.contains(WidgetState.focused)
                    ? _fillRing
                    : null,
              ),
            ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style:
            OutlinedButton.styleFrom(
              foregroundColor: AppColors.text,
              minimumSize: const Size(48, 48),
              shape: _shape,
              textStyle: base.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ).copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) =>
                    focusRingVisible && states.contains(WidgetState.focused)
                    ? _ring
                    : const BorderSide(color: AppColors.outline, width: 1.5),
              ),
            ),
      ),
      textButtonTheme: TextButtonThemeData(
        style:
            TextButton.styleFrom(
              foregroundColor: AppColors.text,
              minimumSize: const Size(48, 48),
              shape: _shape,
              textStyle: base.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ).copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) =>
                    focusRingVisible && states.contains(WidgetState.focused)
                    ? _ring
                    : null,
              ),
            ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(_shape),
          side: WidgetStateProperty.resolveWith(
            (states) => focusRingVisible && states.contains(WidgetState.focused)
                ? _ring
                : null,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceHigh,
        selectedColor: AppColors.fill,
        checkmarkColor: AppColors.onFill,
        labelStyle: base.textTheme.labelLarge?.copyWith(color: AppColors.text),
        secondaryLabelStyle: base.textTheme.labelLarge?.copyWith(
          color: AppColors.onFill,
          fontWeight: FontWeight.w700,
        ),
        side: WidgetStateBorderSide.resolveWith(
          (states) => focusRingVisible && states.contains(WidgetState.focused)
              ? _ring
              : BorderSide(
                  color: states.contains(WidgetState.selected)
                      ? AppColors.fill
                      : AppColors.text.withValues(alpha: 0.08),
                  width: states.contains(WidgetState.selected) ? 1.5 : 1,
                ),
        ),
        shape: _shape,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.medium),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.medium),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: _shape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.large),
          side: BorderSide(color: AppColors.text.withValues(alpha: 0.08)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.medium),
          side: BorderSide(color: AppColors.text.withValues(alpha: 0.08)),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: AppColors.textMuted,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.large),
          ),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.accent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceHigh,
        contentTextStyle: base.textTheme.bodyMedium?.copyWith(
          color: AppColors.text,
        ),
        // The default is a dark blue, hard to read on this surface.
        actionTextColor: AppColors.accent,
        closeIconColor: AppColors.textMuted,
        behavior: SnackBarBehavior.floating,
        shape: _shape,
      ),
    );
  }
}
