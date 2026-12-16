import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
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
    return SchoolDates.iso((at ?? DateTime.now()).toUtc());
  }
  final location = schoolLocation(value);
  return SchoolDates.iso(tz.TZDateTime.from(at ?? DateTime.now(), location));
}

String schoolToday(Workspace work, {DateTime? at}) => schoolDay(
  work.catalog['school']?['timeZone'] ?? work.catalog['school']?['timezone'],
  at: at,
);
