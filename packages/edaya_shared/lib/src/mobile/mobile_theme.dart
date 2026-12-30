import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/edaya_tokens.g.dart';
import '../app/edaya_typography.dart';
import '../app/theme.dart';

/// Colors Material has no role for. Values come from the EDAYA tokens; the dark
/// frame is the same navy, darker, so it stands apart from the dark canvas.
@immutable
class MobileColors extends ThemeExtension<MobileColors> {
  const MobileColors._({
    required this.frame,
    required this.onFrame,
    required this.onFrameMuted,
    required this.frameFill,
    required this.frameAccent,
    required this.neutral,
    required this.neutralSoft,
    required this.info,
    required this.infoSoft,
    required this.ok,
    required this.okSoft,
    required this.warn,
    required this.warnSoft,
    required this.danger,
    required this.dangerSoft,
  });

  final Color frame, onFrame, onFrameMuted, frameFill, frameAccent;
  final Color neutral, neutralSoft, info, infoSoft, ok, okSoft;
  final Color warn, warnSoft, danger, dangerSoft;

  static final light = MobileColors._(
    frame: EdayaTokens.darkBackground,
    onFrame: EdayaTokens.lightCard,
    onFrameMuted: EdayaTokens.darkMutedForeground,
    frameFill: EdayaTokens.lightCard.withValues(alpha: .12),
    frameAccent: EdayaTokens.darkPrimary,
    neutral: EdayaTokens.lightMutedForeground,
    neutralSoft: EdayaTokens.lightMuted,
    info: EdayaTokens.lightSky,
    infoSoft: EdayaTokens.lightSkySoft,
    ok: EdayaTokens.lightSuccess,
    okSoft: EdayaTokens.lightSuccessSoft,
    warn: EdayaTokens.lightHighlight,
    warnSoft: EdayaTokens.lightHighlightSoft,
    danger: EdayaTokens.lightDestructive,
    dangerSoft: EdayaTokens.lightDestructiveSoft,
  );

  static final dark = MobileColors._(
    frame: HSLColor.fromColor(
      EdayaTokens.darkBackground,
    ).withLightness(.08).toColor(),
    onFrame: EdayaTokens.lightCard,
    onFrameMuted: EdayaTokens.darkMutedForeground,
    frameFill: EdayaTokens.lightCard.withValues(alpha: .12),
    frameAccent: EdayaTokens.darkPrimary,
    neutral: EdayaTokens.darkMutedForeground,
    neutralSoft: EdayaTokens.darkMuted,
    info: EdayaTokens.darkSky,
    infoSoft: EdayaTokens.darkSkySoft,
    ok: EdayaTokens.darkSuccess,
    okSoft: EdayaTokens.darkSuccessSoft,
    warn: EdayaTokens.darkHighlight,
    warnSoft: EdayaTokens.darkHighlightSoft,
    danger: EdayaTokens.darkDestructive,
    dangerSoft: EdayaTokens.darkDestructiveSoft,
  );

  /// Null outside [MobileTheme], which lets shared widgets adapt.
  static MobileColors? maybeOf(BuildContext context) =>
      Theme.of(context).extension<MobileColors>();

  /// Falls back to the brightness of the current theme.
  static MobileColors of(BuildContext context) =>
      maybeOf(context) ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);

  @override
  MobileColors copyWith() => this;

  @override
  MobileColors lerp(MobileColors? other, double t) =>
      t < .5 ? this : other ?? this;
}

/// Meaning carried by color. Always paired with a word or an icon.
enum MobileTone {
  neutral,
  info,
  success,
  warning,
  error;

  (Color background, Color foreground) of(MobileColors c) => switch (this) {
    neutral => (c.neutralSoft, c.neutral),
    info => (c.infoSoft, c.info),
    success => (c.okSoft, c.ok),
    warning => (c.warnSoft, c.warn),
    error => (c.dangerSoft, c.danger),
  };
}

/// Text sizes between the shared type styles, for dense rows.
abstract final class MobileText {
  static const detail = 13.0;
  static const row = 15.0;
  static const section = EdayaTokens.typeFeatureTitle;
  static const tile = 22.0;
  static const title = 26.0;
  static const figure = 32.0;

  /// The one number a page is about.
  static const hero = 44.0;

  static const spacing = 0.0;
}

abstract final class MobileElevation {
  static const flat = 0.0;
  static const floating = 2.0;
}

/// States on the navy frame, readable in both themes.
abstract final class MobileFrameTone {
  static const ok = EdayaTokens.darkSuccess;
  static const warn = EdayaTokens.darkHighlight;
  static const danger = EdayaTokens.darkDestructive;
}

abstract final class MobileCorner {
  static const bar = 4.0;
  static const tag = 6.0;
  static const indicator = 14.0;
  static const floating = 16.0;
  static const surface = 12.0;
  static const control = 10.0;
  static const sheet = EdayaTokens.radiusOverlay;
}

abstract final class MobileTheme {
  static ThemeData get light => _build(AppTheme.light, MobileColors.light);
  static ThemeData get dark => _build(AppTheme.dark, MobileColors.dark);

  static ThemeData _build(ThemeData base, MobileColors c) {
    final scheme = base.colorScheme;
    final clear = scheme.surface.withValues(alpha: 0);
    final control = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(MobileCorner.control),
    );
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(MobileCorner.control),
          borderSide: BorderSide(color: color, width: width),
        );
    ButtonStyle shaped(ButtonStyle? style) => (style ?? const ButtonStyle())
        .copyWith(shape: WidgetStatePropertyAll(control));
    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        // Material spaces its running text out; Inter does not need it.
        bodyLarge: base.textTheme.bodyLarge?.copyWith(
          letterSpacing: MobileText.spacing,
        ),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(
          letterSpacing: MobileText.spacing,
        ),
      ),
      extensions: [c],
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: c.frame,
        foregroundColor: c.onFrame,
        surfaceTintColor: clear,
        centerTitle: false,
        titleTextStyle: EdayaTypography.heading(
          fontSize: EdayaTokens.typeFeatureTitle,
          color: c.onFrame,
        ),
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: MobileElevation.flat,
        margin: const EdgeInsets.only(bottom: EdayaTokens.spaceSm),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MobileCorner.surface),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        border: field(scheme.outline),
        enabledBorder: field(scheme.outline),
        focusedBorder: field(scheme.primary, 2),
        errorBorder: field(scheme.error),
        focusedErrorBorder: field(scheme.error, 2),
        disabledBorder: field(scheme.outlineVariant),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: shaped(base.filledButtonTheme.style),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: shaped(base.outlinedButtonTheme.style).copyWith(
          backgroundColor: WidgetStatePropertyAll(scheme.surface),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.onSurfaceVariant
                : scheme.onSurface,
          ),
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? scheme.outlineVariant
                  : scheme.outline,
            ),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: shaped(
          base.textButtonTheme.style,
        ).copyWith(minimumSize: const WidgetStatePropertyAll(Size(48, 48))),
      ),
      floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
        elevation: MobileElevation.floating,
        highlightElevation: MobileElevation.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MobileCorner.floating),
        ),
      ),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(
        backgroundColor: base.scaffoldBackgroundColor,
        dragHandleColor: scheme.outline.withValues(alpha: .5),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: clear,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MobileCorner.surface),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.brightness == Brightness.dark
            ? EdayaTokens.darkMuted
            : EdayaTokens.lightForeground,
        contentTextStyle: base.textTheme.bodyMedium?.copyWith(
          color: EdayaTokens.lightCard,
        ),
        actionTextColor: c.frameAccent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MobileCorner.surface),
        ),
      ),
      // Tabs sit on the navy frame and look like its other choices.
      tabBarTheme: TabBarThemeData(
        dividerColor: clear,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: c.onFrame,
          borderRadius: BorderRadius.circular(MobileCorner.control),
        ),
        labelColor: EdayaTokens.darkBackground,
        unselectedLabelColor: c.onFrame,
        labelStyle: base.textTheme.labelLarge,
        unselectedLabelStyle: base.textTheme.labelLarge,
        splashBorderRadius: BorderRadius.circular(MobileCorner.control),
      ),
      listTileTheme: base.listTileTheme.copyWith(minTileHeight: 56),
    );
  }
}
