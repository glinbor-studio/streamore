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

  /// Light around the element with the remote focus.
  static const focusGlow = Color(0xB33DAEFF);

  /// Gradients of the artwork generated for titles and channels without an
  /// image. Muted, so real artwork still stands out, and with neighbours far
  /// apart in hue, so consecutive channels look different.
  static const artwork = <(Color, Color)>[
    (Color(0xFF35669E), Color(0xFF1F275D)),
    (Color(0xFF975032), Color(0xFF382A13)),
    (Color(0xFF2A6D6B), Color(0xFF16303A)),
    (Color(0xFF794FA9), Color(0xFF3F2146)),
    (Color(0xFF5A6A2D), Color(0xFF203115)),
    (Color(0xFFA24265), Color(0xFF4B1F20)),
    (Color(0xFF576478), Color(0xFF2A2B3A)),
    (Color(0xFF7D5E2A), Color(0xFF2F2E10)),
    (Color(0xFF545AB6), Color(0xFF312454)),
    (Color(0xFF326F4C), Color(0xFF16312B)),
    (Color(0xFF8F4A8B), Color(0xFF422235)),
    (Color(0xFF2B6B82), Color(0xFF192D4B)),
  ];
}

/// Icons used in more than one place.
abstract final class AppIcons {
  /// Series, idle. A stack of videos: a screen looks like live television.
  static const IconData series = Icons.video_library_outlined;

  /// Series, selected.
  static const IconData seriesSelected = Icons.video_library;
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

/// Look of the element with the keyboard or remote focus: a light ring, a
/// dark line inside it so it also shows on bright artwork and on the white
/// fill, and a blue glow outside.
abstract final class AppFocus {
  /// Width of the ring.
  static const ringWidth = 3.0;

  /// Width of the dark line inside the ring.
  static const gapWidth = 2.0;

  /// How far the glow reaches; whatever clips a card must leave this room.
  static const glowReach = 16.0;
}

/// Paints the glow outside a rounded rectangle and, with [gap], the dark line
/// that goes inside its ring.
class FocusGlowPainter extends CustomPainter {
  /// Creates the painter for corners of [borderRadius].
  const new({required this.borderRadius, this.gap = false, this.spread = 0});

  /// Corner radius of the focused element.
  final double borderRadius;

  /// Whether to paint the dark line.
  final bool gap;

  /// How far outside the element its ring ends.
  final double spread;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(borderRadius),
    ).inflate(spread);
    // Cut out by hand: the outer blur style paints the inside of large
    // shapes on some renderers.
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(shape.outerRect.inflate(AppFocus.glowReach * 2))
          ..addRRect(shape),
      )
      ..drawRRect(
        shape,
        Paint()
          ..color = AppColors.focusGlow
          ..maskFilter = const MaskFilter.blur(
            BlurStyle.normal,
            AppFocus.glowReach / 2,
          ),
      )
      ..restore();
    if (!gap) return;
    canvas.drawRRect(
      shape.deflate(AppFocus.ringWidth + AppFocus.gapWidth / 2),
      Paint()
        ..color = AppColors.background
        ..style = PaintingStyle.stroke
        ..strokeWidth = AppFocus.gapWidth,
    );
  }

  @override
  bool shouldRepaint(FocusGlowPainter oldDelegate) =>
      borderRadius != oldDelegate.borderRadius ||
      gap != oldDelegate.gap ||
      spread != oldDelegate.spread;
}

/// Rounded border of the filled text fields that keeps a floating label
/// inside the box.
///
/// An outline border puts the label on its top edge; with the edge
/// invisible, the label looked like it overlapped the field. Not being an
/// outline, it floats inside, as in any filled field, while keeping the
/// rounded corners and the focus ring.
///
/// Fields that are not outlines put their text at the top, so a field
/// taller than its text, such as a search with an icon, sets
/// `textAlignVertical: TextAlignVertical.center`.
class _FieldBorder extends OutlineInputBorder {
  const new({super.borderSide, super.borderRadius});

  @override
  bool get isOutline => false;

  @override
  _FieldBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => _FieldBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  // The default ones turn it back into an outline.
  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is _FieldBorder
      ? _FieldBorder(
          borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
          borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
        )
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is _FieldBorder
      ? _FieldBorder(
          borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
          borderRadius: BorderRadius.lerp(borderRadius, b.borderRadius, t)!,
        )
      : super.lerpTo(b, t);
}

/// Shape of what has the white fill. A side aligned outside is drawn as the
/// focus ring, set apart by a dark line: touching the fill it would not show.
class _FillShape extends RoundedRectangleBorder {
  const new({super.side, super.borderRadius});

  @override
  _FillShape copyWith({BorderSide? side, BorderRadiusGeometry? borderRadius}) =>
      _FillShape(
        side: side ?? this.side,
        borderRadius: borderRadius ?? this.borderRadius,
      );

  // The default ones turn it into a plain rounded rectangle.
  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      a is _FillShape ? (t < 0.5 ? a : this) : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) =>
      b is _FillShape ? (t < 0.5 ? this : b) : super.lerpTo(b, t);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.strokeAlign != BorderSide.strokeAlignOutside) {
      super.paint(canvas, rect, textDirection: textDirection);
      return;
    }
    final fill = borderRadius.resolve(textDirection).toRRect(rect);
    Paint line(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = width;
    canvas
      ..drawRRect(
        fill.inflate(AppFocus.gapWidth / 2),
        line(AppColors.background, AppFocus.gapWidth),
      )
      ..drawRRect(
        fill.inflate(AppFocus.gapWidth + side.width / 2),
        line(side.color, side.width),
      );
  }
}

/// Builds the app [ThemeData].
abstract final class AppTheme {
  /// Ring shown on a focused button or chip.
  static const _ring = BorderSide(
    color: AppColors.text,
    width: AppFocus.ringWidth,
  );

  /// Ring of whatever has the white fill, drawn apart by [_FillShape].
  static const _fillRing = BorderSide(
    color: AppColors.text,
    width: AppFocus.ringWidth,
    strokeAlign: BorderSide.strokeAlignOutside,
  );

  /// Glow of a focused button. The builder is always set: adding or removing
  /// it would rebuild the button and lose its focus.
  static ButtonLayerBuilder _glow({required bool visible, double spread = 0}) =>
      (context, states, child) => CustomPaint(
        painter: visible && states.contains(WidgetState.focused)
            ? FocusGlowPainter(borderRadius: AppRadii.medium, spread: spread)
            : null,
        child: child,
      );

  static final OutlinedBorder _shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadii.medium),
  );

  static final OutlinedBorder _fillShape = _FillShape(
    borderRadius: BorderRadius.circular(AppRadii.medium),
  );

  /// Title of a screen or dialog, like the one of a selector sheet.
  static const TextStyle _titleStyle = TextStyle(
    fontFamily: 'Archivo',
    fontSize: 22,
    height: 28 / 22,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: FontWeight.w800,
    color: AppColors.text,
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
        titleTextStyle: _titleStyle,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style:
            FilledButton.styleFrom(
              backgroundColor: AppColors.fill,
              foregroundColor: AppColors.onFill,
              minimumSize: const Size(48, 48),
              shape: _fillShape,
              textStyle: base.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ).copyWith(
              backgroundBuilder: _glow(
                visible: focusRingVisible,
                spread: AppFocus.gapWidth + AppFocus.ringWidth,
              ),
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
              backgroundBuilder: _glow(visible: focusRingVisible),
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
              backgroundBuilder: _glow(visible: focusRingVisible),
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
          backgroundBuilder: _glow(visible: focusRingVisible),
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
              ? (states.contains(WidgetState.selected) ? _fillRing : _ring)
              : BorderSide(
                  color: states.contains(WidgetState.selected)
                      ? AppColors.fill
                      : AppColors.text.withValues(alpha: 0.08),
                  width: states.contains(WidgetState.selected) ? 1.5 : 1,
                ),
        ),
        shape: _fillShape,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        border: _FieldBorder(
          borderRadius: BorderRadius.circular(AppRadii.medium),
          borderSide: BorderSide.none,
        ),
        focusedBorder: _FieldBorder(
          borderRadius: BorderRadius.circular(AppRadii.medium),
          borderSide: focusRingVisible
              ? _ring
              : const BorderSide(color: AppColors.accent, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: _shape,
      ),
      dialogTheme: DialogThemeData(
        titleTextStyle: _titleStyle,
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
