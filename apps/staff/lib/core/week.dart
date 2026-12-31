import 'package:timezone/timezone.dart' as tz;

import 'school_today.dart';
import 'workspace.dart';

const weekdayKeys = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];

String weekdayName(String? key, String Function(String en, String fr) t) => switch (key) {
  'monday' => t('Monday', 'Lundi'),
  'tuesday' => t('Tuesday', 'Mardi'),
  'wednesday' => t('Wednesday', 'Mercredi'),
  'thursday' => t('Thursday', 'Jeudi'),
  'friday' => t('Friday', 'Vendredi'),
  'saturday' => t('Saturday', 'Samedi'),
  'sunday' => t('Sunday', 'Dimanche'),
  _ => '—',
};

/// Days are UTC midnights that stand for a calendar day at the school.
DateTime? dayOf(String? iso) {
  final parts = (iso ?? '').split('T').first.split('-').map(int.tryParse).toList();
  return parts.length != 3 || parts.contains(null)
      ? null
      : DateTime.utc(parts[0]!, parts[1]!, parts[2]!);
}

String dayKey(DateTime day) => day.toIso8601String().substring(0, 10);
DateTime mondayOf(DateTime day) => DateTime.utc(day.year, day.month, day.day - (day.weekday - 1));
DateTime addDays(DateTime day, int days) => DateTime.utc(day.year, day.month, day.day + days);

String clockText(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

int? minutesOf(String clock) {
  final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)').firstMatch(clock);
  return match == null ? null : int.parse(match[1]!) * 60 + int.parse(match[2]!);
}

/// The school's wall clock at [instant], as a UTC-backed value.
DateTime wallClock(Workspace work, DateTime instant) {
  final local = tz.TZDateTime.from(instant, schoolLocation(work.timeZone));
  return DateTime.utc(local.year, local.month, local.day, local.hour, local.minute);
}

/// Weekly times are stored on the server's clock. These two turn them into
/// what the school's wall shows and back, on a given day.
String serverClock(Workspace work, String day, String time) =>
    schoolInstant(work, day, time).toIso8601String().substring(11, 16);

String schoolClock(Workspace work, String day, String? time) {
  final date = dayOf(day);
  final minutes = time == null ? null : minutesOf(time);
  if (date == null || minutes == null) return time ?? '';
  final wall = wallClock(work, date.add(Duration(minutes: minutes)));
  return clockText(wall.hour * 60 + wall.minute);
}
