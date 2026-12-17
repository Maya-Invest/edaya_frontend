import 'package:flutter/foundation.dart';
import 'package:levit_flutter/levit_flutter.dart';

/// Each mode owns its clock. Capturing it keeps delayed work on the same day.
class SchoolClock {
  const SchoolClock({this.demo = false});
  final bool demo;
  static final demoDate = DateTime.utc(2026, 11, 10, 10, 15);
  @visibleForTesting
  static DateTime? sample;

  DateTime read() => demo ? demoDate : sample ?? DateTime.now();
  static SchoolClock of(LevitScope? scope) =>
      (scope ?? Levit.currentScope).findOrNull<SchoolClock>() ??
      const SchoolClock();
  static DateTime now() => of(null).read();
}
