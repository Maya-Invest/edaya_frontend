import 'package:edaya_shared/design.dart';
import 'package:flutter/material.dart';

/// Logical pixels. The shared identity owns the primitives. These roles own
/// the more compact web composition. Text scaling never scales the gutters.
abstract final class Desk {
  static const version = '1.3.0';
  static const micro = EdayaTokens.spaceXs;
  static const related = EdayaTokens.spaceSm;
  static const inset = EdayaTokens.spaceMd;
  static const group = EdayaTokens.spaceLg;
  static const section = EdayaTokens.spaceXl;
  static const generous = EdayaTokens.spaceXxl;
  static const tagRadius = 6.0;
  static const controlRadius = 8.0;
  static const panelRadius = 8.0;
  static const dialogRadius = 12.0;
  static const actionFace = 36.0;
  static const target = 48.0;
  static const controlHeight = 40.0;
  static const field = 44.0;
  static const icon = 18.0;
  static const tableHead = 40.0;
  static const row = 52.0;
  static const detailedRow = 72.0;
  static const actions = 128.0;
  static const column = 132.0;
  static const maxPage = 1440.0;
  static const maxReading = 800.0;
  static const maxForm = 512.0;
  static const sidebar = 240.0;
  static const rail = 64.0;
  static const phone = 600.0;
  static const railAt = 720.0;
  static const railHeight = 800.0;
  static const sidebarAt = 944.0;
  static const search = 256.0;
  static const facet = 188.0;
  static bool stackFilters(double width, TextScaler scaler) =>
      width < search + related + facet || scaler.scale(14) > 16;
  static const split = 804.0;
  static const calendarCell = 48.0;
  static const timeAxis = 64.0;
  static const dayColumn = 112.0;
  static const hour = 80.0;
  static const weekWidth = timeAxis + 7 * dayColumn;
  static const monthSplit = 720.0;
  static const quick = Duration(milliseconds: 150);
  static const standard = Duration(milliseconds: 200);

  static double gutter(double viewport) => viewport < phone ? group : section;
  static DeskNavigation navigation(Size window) {
    if (window.width >= sidebarAt) return DeskNavigation.sidebar;
    if (window.width >= railAt && window.height >= railHeight) {
      return DeskNavigation.rail;
    }
    return DeskNavigation.drawer;
  }

  static bool showGrid(double width, int columns, TextScaler scaler) =>
      width >= columns * column && scaler.scale(14) <= 16;
  static Duration motion(BuildContext context, Duration duration) =>
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
      ? Duration.zero
      : duration;
}

enum DeskNavigation { sidebar, rail, drawer }

/// A tone conveys meaning, never a backend enum. The feature chooses the tone.
enum DeskTone { neutral, info, success, warning, danger }

typedef DeskInk = ({Color ink, Color fill});

extension DeskColors on ColorScheme {
  Color get selectionFill => Color.alphaBlend(
    primary.withValues(alpha: brightness == Brightness.dark ? .10 : .08),
    surface,
  );
  Color get selectionInk =>
      brightness == Brightness.dark ? primary : onPrimaryContainer;
  DeskInk tone(DeskTone role) {
    final dark = brightness == Brightness.dark;
    return switch (role) {
      DeskTone.neutral => (ink: onSurface, fill: surfaceContainerLow),
      DeskTone.info => (
        ink: dark ? EdayaTokens.darkSky : EdayaTokens.lightSky,
        fill: dark ? EdayaTokens.darkSkySoft : EdayaTokens.lightSkySoft,
      ),
      DeskTone.success => (
        ink: dark ? EdayaTokens.darkSuccess : EdayaTokens.lightSuccess,
        fill: dark ? EdayaTokens.darkSuccessSoft : EdayaTokens.lightSuccessSoft,
      ),
      DeskTone.warning => (
        ink: dark ? EdayaTokens.darkHighlight : EdayaTokens.lightHighlight,
        fill: dark
            ? EdayaTokens.darkHighlightSoft
            : EdayaTokens.lightHighlightSoft,
      ),
      DeskTone.danger => (ink: onErrorContainer, fill: errorContainer),
    };
  }
}
