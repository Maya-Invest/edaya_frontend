import 'package:flutter/material.dart';

/// EDAYA semantic colors. Every value comes from the brand palette; only the
/// dark navigation frame is a deeper step of brand navy.
@immutable
class Ed extends ThemeExtension<Ed> {
  const Ed({
    required this.frame,
    required this.onFrame,
    required this.onFrameMuted,
    required this.canvas,
    required this.surface,
    required this.fill,
    required this.ink,
    required this.muted,
    required this.line,
    required this.outline,
    required this.primary,
    required this.primaryHover,
    required this.onPrimary,
    required this.tint,
    required this.onTint,
    required this.wash,
    required this.ok,
    required this.okSoft,
    required this.warn,
    required this.warnSoft,
    required this.danger,
    required this.dangerHover,
    required this.onDanger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
    required this.seriesTotal,
    required this.seriesWarn,
    required this.seriesBad,
  });

  final Color frame, onFrame, onFrameMuted;
  final Color canvas, surface, fill, ink, muted, line, outline;
  final Color primary, primaryHover, onPrimary, tint, onTint, wash;
  final Color ok, okSoft, warn, warnSoft;
  final Color danger, dangerHover, onDanger, dangerSoft, info, infoSoft;
  final Color seriesTotal, seriesWarn, seriesBad;

  static const sky = Color(0xFF60A5FA);
  static const amber = Color(0xFFFBBF24);
  static const slate = Color(0xFF64748B);
  static const blue = Color(0xFF2563EB);

  static const light = Ed(
    frame: Color(0xFF0F172A),
    onFrame: Color(0xFFFFFFFF),
    onFrameMuted: Color(0xFFCBD5E1),
    canvas: Color(0xFFF0F7FF),
    surface: Color(0xFFFFFFFF),
    fill: Color(0xFFF1F5F9),
    ink: Color(0xFF1E293B),
    muted: Color(0xFF5B6B82),
    line: Color(0xFFE2E8F0),
    outline: Color(0xFF64748B),
    primary: Color(0xFF2563EB),
    primaryHover: Color(0xFF1D4ED8),
    onPrimary: Color(0xFFFFFFFF),
    tint: Color(0xFFDBEAFE),
    onTint: Color(0xFF1E40AF),
    wash: Color(0xFFEFF6FF),
    ok: Color(0xFF15803D),
    okSoft: Color(0xFFF0FDF4),
    warn: Color(0xFF92400E),
    warnSoft: Color(0xFFFEF3C7),
    danger: Color(0xFFB91C1C),
    dangerHover: Color(0xFF991B1B),
    onDanger: Color(0xFFFFFFFF),
    dangerSoft: Color(0xFFFEF2F2),
    info: Color(0xFF1D4ED8),
    infoSoft: Color(0xFFE0F2FE),
    seriesTotal: Color(0xFF2563EB),
    seriesWarn: Color(0xFFD97706),
    seriesBad: Color(0xFFB91C1C),
  );

  static const dark = Ed(
    frame: Color(0xFF0A1020),
    onFrame: Color(0xFFFFFFFF),
    onFrameMuted: Color(0xFFCBD5E1),
    canvas: Color(0xFF0F172A),
    surface: Color(0xFF1E293B),
    fill: Color(0xFF334155),
    ink: Color(0xFFF1F5F9),
    muted: Color(0xFFCBD5E1),
    line: Color(0xFF334155),
    outline: Color(0xFF94A3B8),
    primary: Color(0xFF60A5FA),
    primaryHover: Color(0xFF93C5FD),
    onPrimary: Color(0xFF0F172A),
    tint: Color(0xFF1E3A8A),
    onTint: Color(0xFFDBEAFE),
    wash: Color(0xFF26344A),
    ok: Color(0xFF86EFAC),
    okSoft: Color(0xFF052E16),
    warn: Color(0xFFFBBF24),
    warnSoft: Color(0xFF451A03),
    danger: Color(0xFFFCA5A5),
    dangerHover: Color(0xFFFECACA),
    onDanger: Color(0xFF450A0A),
    dangerSoft: Color(0xFF450A0A),
    info: Color(0xFF93C5FD),
    infoSoft: Color(0xFF172554),
    seriesTotal: Color(0xFF3B82F6),
    seriesWarn: Color(0xFFD08A0C),
    seriesBad: Color(0xFFDC2626),
  );

  @override
  Ed copyWith() => this;

  @override
  Ed lerp(Ed? other, double t) => t < .5 ? this : other ?? this;
}

extension EdContext on BuildContext {
  Ed get ed => Theme.of(this).extension<Ed>()!;
  TextTheme get type => Theme.of(this).textTheme;
}

abstract final class Gap {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class Corner {
  static const control = 8.0;
  static const surface = 12.0;
  static const sheet = 24.0;
}

/// Wide enough for the sidebar to stay on screen.
const desktopBreakpoint = 960.0;

/// Fingers rather than a pointer: controls keep 44 px targets.
bool isCompact(BuildContext context) => MediaQuery.sizeOf(context).width < 640;

const tabular = [FontFeature.tabularFigures()];

/// [fonts] is the package that carries Inter and Poppins. Without it the app
/// declares both itself.
ThemeData edayaTheme(Brightness brightness, {String? fonts}) {
  final c = brightness == Brightness.dark ? Ed.dark : Ed.light;
  TextStyle inter(double size, FontWeight weight, {double height = 1.45, Color? color}) =>
      TextStyle(
        fontFamily: 'Inter',
        package: fonts,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: 0,
        color: color ?? c.ink,
      );
  TextStyle poppins(double size, {double height = 1.25}) => TextStyle(
    fontFamily: 'Poppins',
    // Poppins has few letters. The web would fetch the others from Google.
    fontFamilyFallback: const ['Inter'],
    package: fonts,
    fontSize: size,
    fontWeight: FontWeight.w600,
    height: height,
    letterSpacing: 0,
    color: c.ink,
  );
  final type = TextTheme(
    displaySmall: poppins(30),
    headlineLarge: poppins(26),
    headlineMedium: poppins(22),
    headlineSmall: poppins(18),
    titleLarge: poppins(18),
    titleMedium: inter(15, FontWeight.w600),
    titleSmall: inter(14, FontWeight.w600),
    bodyLarge: inter(15, FontWeight.w400, height: 1.5),
    bodyMedium: inter(14, FontWeight.w400),
    bodySmall: inter(13, FontWeight.w400, color: c.muted),
    labelLarge: inter(14, FontWeight.w600),
    labelMedium: inter(13, FontWeight.w500),
    labelSmall: inter(12, FontWeight.w500, color: c.muted),
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Corner.control));
  ButtonStyle button({
    required Color bg,
    required Color fg,
    required Color hover,
    BorderSide? side,
  }) => ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(40, 38)),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 14, vertical: 9)),
    shape: WidgetStatePropertyAll(shape),
    elevation: const WidgetStatePropertyAll(0),
    textStyle: WidgetStatePropertyAll(type.labelLarge!.copyWith(height: 1.2)),
    foregroundColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled) ? c.muted : fg,
    ),
    backgroundColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled)
          ? (bg.a == 0 ? bg : c.fill)
          : s.contains(WidgetState.hovered) || s.contains(WidgetState.pressed)
          ? hover
          : bg,
    ),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    side: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.focused)
          ? BorderSide(color: c.ink, width: 2)
          : side == null
          ? BorderSide.none
          : s.contains(WidgetState.disabled)
          ? BorderSide(color: c.line)
          : side,
    ),
  );
  OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Corner.control),
    borderSide: BorderSide(color: color, width: width),
  );
  return ThemeData(
    brightness: brightness,
    fontFamily: 'Inter',
    package: fonts,
    extensions: [c],
    scaffoldBackgroundColor: c.canvas,
    canvasColor: c.surface,
    dividerColor: c.line,
    splashFactory: NoSplash.splashFactory,
    hoverColor: c.wash,
    focusColor: c.tint,
    highlightColor: Colors.transparent,
    textTheme: type,
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      primaryContainer: c.tint,
      onPrimaryContainer: c.onTint,
      secondary: c.primary,
      onSecondary: c.onPrimary,
      secondaryContainer: c.wash,
      onSecondaryContainer: c.ink,
      error: c.danger,
      onError: c.onDanger,
      errorContainer: c.dangerSoft,
      onErrorContainer: c.danger,
      surface: c.surface,
      onSurface: c.ink,
      onSurfaceVariant: c.muted,
      outline: c.outline,
      outlineVariant: c.line,
      surfaceTint: Colors.transparent,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: button(bg: c.primary, fg: c.onPrimary, hover: c.primaryHover),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button(
        bg: c.surface,
        fg: c.ink,
        hover: c.wash,
        side: BorderSide(color: c.outline.withValues(alpha: .55)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: button(bg: c.surface.withValues(alpha: 0), fg: c.primary, hover: c.wash),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: c.muted,
        minimumSize: const Size(38, 38),
        iconSize: 20,
        shape: shape,
        hoverColor: c.wash,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      hintStyle: type.bodyMedium!.copyWith(color: c.muted),
      helperStyle: type.bodySmall,
      helperMaxLines: 4,
      errorMaxLines: 3,
      errorStyle: type.bodySmall!.copyWith(color: c.danger, fontWeight: FontWeight.w500),
      enabledBorder: border(c.outline.withValues(alpha: .7)),
      disabledBorder: border(c.line),
      focusedBorder: border(c.primary, 2),
      errorBorder: border(c.danger),
      focusedErrorBorder: border(c.danger, 2),
    ),
    checkboxTheme: CheckboxThemeData(
      side: BorderSide(color: c.outline, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.onPrimary : c.surface,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.primary : c.outline,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      thumbIcon: const WidgetStatePropertyAll(null),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 400),
      textStyle: inter(12, FontWeight.w500, color: c.surface),
      decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(6)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: brightness == Brightness.dark ? c.fill : c.ink,
      contentTextStyle: inter(14, FontWeight.w500, color: Colors.white),
      actionTextColor: Ed.sky,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Corner.surface)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Corner.surface)),
      titleTextStyle: type.headlineSmall,
      contentTextStyle: type.bodyMedium,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(c.outline.withValues(alpha: .45)),
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(6),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.primary),
  );
}
