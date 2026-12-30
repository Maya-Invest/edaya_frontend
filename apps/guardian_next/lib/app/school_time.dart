import 'package:timezone/timezone.dart' as tz;

/// The time on the school's clock, wherever the family is.
DateTime atSchool(DateTime at, String zone) {
  try {
    return tz.TZDateTime.from(at, tz.getLocation(zone));
  } on Object {
    return at.toUtc();
  }
}

/// A day on the school's calendar, such as a due date. It has no hour, so it
/// must not move with the device's time zone; noon keeps it in place.
DateTime calendarDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day, 12);
