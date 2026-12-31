import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'clock.dart';
import 'school_dates.dart';
import 'workspace.dart';

final _zones = (() {
  tz_data.initializeTimeZones();
  return tz.timeZoneDatabase;
})();

tz.Location schoolLocation(String? zone) {
  final value = zone?.trim() ?? '';
  if (value.isEmpty || value == 'UTC' || value == 'Etc/UTC') return tz.UTC;
  return _zones.get(value);
}

/// Resolve the civil day at the school, even when the operator is traveling.
/// An unknown configured zone fails closed instead of guessing device time.
String schoolDay(String? zone, {DateTime? at}) {
  final value = zone?.trim() ?? '';
  if (value.isEmpty || value == 'UTC' || value == 'Etc/UTC') {
    return SchoolDates.iso((at ?? now()).toUtc());
  }
  final location = schoolLocation(value);
  return SchoolDates.iso(tz.TZDateTime.from(at ?? now(), location));
}

String schoolToday(Workspace work, {DateTime? at}) =>
    schoolDay(work.catalog['school']?['timeZone'] ?? work.catalog['school']?['timezone'], at: at);

/// The clock on the school's wall at one instant, as text without a zone.
String? schoolTime(Workspace work, String? iso) {
  final instant = iso == null ? null : DateTime.tryParse(iso);
  if (instant == null) return null;
  DateTime wall;
  try {
    wall = tz.TZDateTime.from(instant, schoolLocation(work.timeZone));
  } catch (_) {
    wall = instant.toUtc();
  }
  return DateTime.utc(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
  ).toIso8601String().substring(0, 16);
}

/// The instant a wall-clock time at the school stands for.
DateTime schoolInstant(Workspace work, String day, String time) {
  final date = day.split('-').map(int.parse).toList();
  final clock = time.split(':').map(int.parse).toList();
  return tz.TZDateTime(
    schoolLocation(work.timeZone),
    date[0],
    date[1],
    date[2],
    clock[0],
    clock[1],
  ).toUtc();
}
