import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';

/// Guardian uses the shared EDAYA mobile design unchanged.
abstract final class PrototypeTheme {
  static ThemeData get light => MobileTheme.light;
  static ThemeData get dark => MobileTheme.dark;
}
