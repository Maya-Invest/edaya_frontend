import 'package:edaya_staff/common/models/record.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

enum Weekday { monday, tuesday, wednesday, thursday, friday, saturday, sunday }

enum GridAction {
  slot('period-def'),
  wizard('period-def-wizard'),
  remove('delete-period-def');

  const GridAction(this.key);
  final String key;
}

enum SetupStep { preset, tweak, preview }

enum PeriodIssue {
  invalid,
  name,
  shortName,
  order,
  time,
  overlap,
  failed,
  forbidden,
  partial,
  stale,
}

typedef GridTarget = ({GridAction action, String year, String? slot});
typedef TimeRange = ({Weekday day, int start, int end});

int? minutes(String input) {
  final match = RegExp(
    r'^([01]?\d|2[0-3]):([0-5]\d)$',
  ).firstMatch(input.trim());
  return match == null
      ? null
      : int.parse(match[1]!) * 60 + int.parse(match[2]!);
}

String clock(int n) =>
    '${(n ~/ 60).toString().padLeft(2, '0')}:${(n % 60).toString().padLeft(2, '0')}';
int snap(num value) => (value / 5).round() * 5;
bool validRange(TimeRange time) =>
    time.start >= 0 && time.start < time.end && time.end < 1440;
bool overlaps(TimeRange a, TimeRange b) =>
    a.day == b.day && a.start < b.end && a.end > b.start;

String slotName(String label, {bool english = false}) {
  final text = label.trim();
  final period = RegExp(
    r'^(?:Period|Période) (\d+)$',
    caseSensitive: false,
  ).firstMatch(text);
  if (period != null) return '${english ? 'Period' : 'Période'} ${period[1]}';
  return switch (text) {
    'Récréation' || 'Break' => english ? 'Break' : 'Récréation',
    'Pause déjeuner' ||
    'Lunch break' => english ? 'Lunch break' : 'Pause déjeuner',
    _ => text,
  };
}

class PeriodSlot {
  const PeriodSlot({
    required this.id,
    required this.year,
    required this.label,
    required this.order,
    required this.time,
    required this.rest,
    required this.teaching,
    this.shortName,
  });
  final String id, year, label;
  final String? shortName;
  final TimeRange time;
  final int order;
  final bool rest, teaching;

  factory PeriodSlot.read(Json row, String school) {
    if (row['schoolId'] != school || row['id'] is! String || row['id'] == '') {
      throw const FormatException('Period identity');
    }
    return PeriodSlot(
      id: row['id'],
      year: row['academicYearId'],
      label: row['name'],
      shortName: row['shortName'],
      order: row['order'],
      time: (
        day: Weekday.values.byName(row['dayOfWeek']),
        start: minutes(row['startTime'])!,
        end: minutes(row['endTime'])!,
      ),
      rest: row['isBreak'] == true,
      teaching: row['isTeachingSlot'] == true,
    );
  }

  Json get payload => {
    'id': id,
    'academicYearId': year,
    'dayOfWeek': time.day.name,
    'name': slotName(label),
    'order': order,
    'startTime': clock(time.start),
    'endTime': clock(time.end),
    'isBreak': rest,
    'isTeachingSlot': !rest && teaching,
    if (shortName != null) 'shortName': shortName!.trim(),
  };
  PeriodSlot at(TimeRange range) => PeriodSlot(
    id: id,
    year: year,
    label: label,
    shortName: shortName,
    order: order,
    time: range,
    rest: rest,
    teaching: teaching,
  );

  PeriodIssue? get issue {
    if (label.trim().isEmpty) return PeriodIssue.name;
    if (shortName case final short?) {
      if (short.trim().isEmpty ||
          short.trim().characters.length > 32 ||
          RegExp(r'[\x00-\x1f\x7f-\x9f\u2028\u2029]').hasMatch(short)) {
        return PeriodIssue.shortName;
      }
    }
    if (order < 1 || order > 0xffffffff) return PeriodIssue.order;
    if (!validRange(time)) return PeriodIssue.time;
    return null;
  }
}

enum Preset { secondary, wednesday, morning, blank }

typedef TemplateRow = ({
  String label,
  int order,
  int start,
  int end,
  bool rest,
});

List<TemplateRow> templateFor(Preset preset) {
  if (preset == Preset.blank) {
    return [(label: '', order: 1, start: 480, end: 525, rest: false)];
  }
  const edges = [480, 525, 570, 585, 630, 675, 720, 810, 855, 900, 915, 960];
  var next = 0;
  return List.generate(preset == Preset.morning ? 6 : 11, (i) {
    final rest = i == 2 || i == 6 || i == 9;
    return (
      label: rest
          ? (i == 6 ? 'Pause déjeuner' : 'Récréation')
          : 'Période ${++next}',
      order: i + 1,
      start: edges[i],
      end: edges[i + 1],
      rest: rest,
    );
  });
}

List<PeriodSlot> expandTemplate(
  String year,
  Set<Weekday> days,
  Set<Weekday> halfDays,
  List<TemplateRow> rows,
) => [
  for (final day in Weekday.values.where(days.contains))
    for (final row in rows)
      PeriodSlot(
        id: '',
        year: year,
        label: slotName(row.label),
        order: row.order,
        time: (day: day, start: row.start, end: row.end),
        rest: row.rest,
        teaching: !row.rest && (!halfDays.contains(day) || row.start < 720),
      ),
];

typedef PlacedSlot = ({PeriodSlot slot, int lane, int count});

/// Concurrent slots can come from an additive template or another client.
/// Give each a separate lane so no record hides another.
List<PlacedSlot> placeSlots(List<PeriodSlot> slots) {
  final result = <PlacedSlot>[];
  for (final day in Weekday.values) {
    final sorted = slots.where((s) => s.time.day == day).toList()
      ..sort((a, b) => a.time.start.compareTo(b.time.start));
    final ends = <int>[];
    final group = <({PeriodSlot slot, int lane})>[];
    void flush() {
      for (final item in group) {
        result.add((slot: item.slot, lane: item.lane, count: ends.length));
      }
      ends.clear();
      group.clear();
    }

    for (final s in sorted) {
      if (ends.every((end) => end <= s.time.start)) flush();
      var lane = ends.indexWhere((end) => end <= s.time.start);
      if (lane < 0) {
        lane = ends.length;
        ends.add(s.time.end);
      } else {
        ends[lane] = s.time.end;
      }
      group.add((slot: s, lane: lane));
    }
    flush();
  }
  return result;
}
