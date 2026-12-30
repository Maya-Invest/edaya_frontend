import 'package:edaya_shared/mobile_design.dart';

abstract final class PrototypeSpacing {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  /// Normative aliases (design-language spec).
  static const screenPadding = md;
  static const cardPadding = md;
  static const sectionGap = xl;
  static const listGap = xs;
}

abstract final class PrototypeRadii {
  static const sm = MobileCorner.control;
  static const md = MobileCorner.surface;
  static const pill = 999.0;
}
