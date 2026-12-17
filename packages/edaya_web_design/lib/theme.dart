import 'package:edaya_shared/design.dart';
import 'package:flutter/material.dart';
import 'foundations.dart';

/// Default is the EDAYA web palette. Respect an explicit Material preference.
ThemeData edayaWebTheme({
  required bool dark,
  bool branded = true,
  bool compact = false,
}) {
  final base = dark ? AppTheme.dark : AppTheme.light;
  final colors = branded
      ? base.colorScheme
      : ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: base.brightness,
        );
  final text = base.textTheme.apply(
    bodyColor: colors.onSurface,
    displayColor: colors.onSurface,
    fontFamilyFallback: const [EdayaTokens.bodyFont],
  );
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Desk.controlRadius),
  );
  final line = colors.outline;
  final surface = branded || dark
      ? colors.surface
      : colors.surfaceContainerLowest;
  final palette = colors.copyWith(
    surface: surface,
    surfaceContainerLow: Color.alphaBlend(
      colors.onSurface.withValues(alpha: dark ? .045 : .025),
      surface,
    ),
    outlineVariant: Color.alphaBlend(
      colors.onSurface.withValues(alpha: dark ? .16 : .105),
      surface,
    ),
  );
  final label = text.labelLarge!.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0,
  );
  return base.copyWith(
    colorScheme: palette,
    focusColor: palette.primary.withValues(alpha: .16),
    hoverColor: palette.primary.withValues(alpha: .06),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: palette.primary,
      selectionColor: palette.primary.withValues(alpha: .24),
      selectionHandleColor: palette.primary,
    ),
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    textTheme: text.copyWith(
      headlineLarge: text.headlineLarge?.copyWith(
        fontSize: 22,
        letterSpacing: -.55,
        height: 1.3,
      ),
      titleLarge: text.titleLarge?.copyWith(
        fontSize: 16,
        letterSpacing: -.25,
        height: 1.4,
      ),
      titleMedium: text.titleMedium?.copyWith(fontSize: 14),
      bodyLarge: text.bodyLarge?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
      ),
      bodyMedium: text.bodyMedium?.copyWith(
        fontWeight: FontWeight.w400,
        fontSize: 13,
        height: 1.45,
        letterSpacing: 0,
      ),
      bodySmall: text.bodySmall?.copyWith(
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: palette.onSurfaceVariant,
      ),
      displaySmall: text.displaySmall?.copyWith(
        fontSize: 26,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      labelLarge: label,
    ),
    scaffoldBackgroundColor: surface,
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.titleLarge?.copyWith(fontSize: 18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Desk.dialogRadius),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 5,
      shadowColor: colors.shadow.withValues(alpha: .24),
      shape: shape.copyWith(side: BorderSide(color: palette.outlineVariant)),
      textStyle: text.bodyMedium,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        animationDuration: Desk.quick,
        textStyle: label,
        shape: shape,
        minimumSize: Size(
          Desk.target,
          compact ? Desk.controlHeight : Desk.actionFace,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: Desk.group,
          vertical: Desk.related,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        animationDuration: Desk.quick,
        textStyle: label,
        shape: shape,
        minimumSize: Size(
          Desk.target,
          compact ? Desk.controlHeight : Desk.actionFace,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      ),
    ),
    dividerTheme: DividerThemeData(color: palette.outlineVariant, thickness: 1),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: colors.onSurfaceVariant,
        iconSize: Desk.icon,
        shape: shape,
        hoverColor: colors.primary.withValues(alpha: .08),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      selectedColor: colors.primaryContainer,
      backgroundColor: surface,
      side: BorderSide(color: palette.outlineVariant),
      showCheckmark: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Desk.tagRadius),
      ),
      labelStyle: label.copyWith(color: colors.onSurface),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size(
          Desk.target,
          compact ? Desk.controlHeight : Desk.actionFace,
        ),
        animationDuration: Desk.quick,
        textStyle: label,
        foregroundColor: colors.onSurface,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        side: BorderSide(color: palette.outlineVariant),
        shape: shape,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      contentPadding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: compact ? 6 : 9,
      ),
      isDense: true,
      labelStyle: base.textTheme.bodyMedium?.copyWith(
        color: colors.onSurfaceVariant,
      ),
      filled: true,
      fillColor: surface,
      prefixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 38),
      suffixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 38),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Desk.controlRadius),
      ),
      constraints: BoxConstraints(
        minHeight: compact ? Desk.controlHeight : Desk.field,
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: palette.primary, width: 2),
        borderRadius: BorderRadius.circular(Desk.controlRadius),
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: line),
        borderRadius: BorderRadius.circular(Desk.controlRadius),
      ),
    ),
  );
}
