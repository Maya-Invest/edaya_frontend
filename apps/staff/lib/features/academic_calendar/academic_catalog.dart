import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:flutter/widgets.dart';

enum CalendarAction {
  create('create'),
  editYear('edit-year'),
  createPeriod('create-period'),
  editPeriod('edit-period'),
  publishYear('publish-year'),
  archiveYear('archive-year'),
  publishPeriod('publish-period'),
  deleteYear('delete-year'),
  deletePeriod('delete-period');

  const CalendarAction(this.query);
  final String query;

  bool get period =>
      this == editPeriod || this == publishPeriod || this == deletePeriod;
  bool get form =>
      this == create ||
      this == editYear ||
      this == createPeriod ||
      this == editPeriod;
  bool get lifecycle =>
      this == publishYear || this == archiveYear || this == publishPeriod;
  bool get destructive =>
      this == deleteYear || this == deletePeriod || this == archiveYear;
  String get permission =>
      lifecycle ? 'SCHOOL_LIFECYCLE_MANAGE' : 'SCHOOL_CONFIGURE';
}

enum CalendarIssue {
  unavailable,
  archived,
  needDraft,
  needPublished,
  alreadyPublished,
  removePeriods,
  name,
  shortName,
  dates,
  excludes,
  outside,
  overlap,
  denied,
  conflict,
  failed,
}

typedef CalendarFields = ({
  String name,
  String shortName,
  String start,
  String end,
  String? type,
});
typedef CalendarTarget = ({CalendarAction action, String? id});

class CalendarRecord {
  CalendarRecord(this.data);
  final Json data;
  String get id => data['id'];
  String get name => data['name'];
  String get shortName => data['shortName'] ?? name;
  String? get type => data['type'];
  String? get yearId => data['academicYearId'];
  String get status => yearId == null
      ? data['status']
      : data['isPublished'] == true
      ? 'published'
      : 'draft';
  String get start => (data['startDate'] as String).substring(0, 10);
  String get end => (data['endDate'] as String).substring(0, 10);
  CalendarFields get fields =>
      (name: name, shortName: shortName, start: start, end: end, type: type);
  bool matches(String query) => [
    name,
    shortName,
    start,
    end,
    status,
  ].any((v) => v.toLowerCase().contains(query));
}

class AcademicCatalog {
  AcademicCatalog(Workspace work) {
    for (final row in yearsFor(work.catalog, work.member)) {
      final y = CalendarRecord(row);
      if (y.yearId != null || years.containsKey(y.id)) {
        throw const FormatException('Invalid year');
      }
      years[y.id] = y;
    }
    final items =
        rows(work.catalog['periods'])
            .where(
              (p) =>
                  p['schoolId'] == work.schoolId &&
                  years.containsKey(p['academicYearId']),
            )
            .toList()
          ..sort(
            (a, b) => (a['startDate'] as String).compareTo(b['startDate']),
          );
    for (final row in items) {
      final p = CalendarRecord(row);
      if (periods.containsKey(p.id)) {
        throw const FormatException('Duplicate period');
      }
      periods[p.id] = p;
    }
  }
  final years = <String, CalendarRecord>{};
  final periods = <String, CalendarRecord>{};
  List<CalendarRecord> forYear(String year) =>
      periods.values.where((p) => p.yearId == year).toList();
  CalendarRecord? record(CalendarTarget target) =>
      target.action.period ? periods[target.id] : years[target.id];
  String? yearFor(CalendarTarget target) =>
      target.action.period ? record(target)?.yearId : target.id;

  CalendarIssue? locked(CalendarTarget target) {
    final a = target.action;
    if (a == CalendarAction.create) return null;
    final y = years[yearFor(target)];
    final item = record(target);
    if (item == null || y == null) return CalendarIssue.unavailable;
    if (y.status == 'archived') return CalendarIssue.archived;
    if (a == CalendarAction.archiveYear && y.status != 'published') {
      return CalendarIssue.needPublished;
    }
    if (!a.form && a != CalendarAction.archiveYear && item.status != 'draft') {
      return CalendarIssue.needDraft;
    }
    if (a == CalendarAction.publishYear &&
        years.values.any((y) => y.status == 'published')) {
      return CalendarIssue.alreadyPublished;
    }
    if (a == CalendarAction.deleteYear && forYear(y.id).isNotEmpty) {
      return CalendarIssue.removePeriods;
    }
    return null;
  }

  CalendarIssue? validate(CalendarTarget target, CalendarFields fields) {
    final reason = locked(target);
    if (reason != null || !target.action.form) return reason;
    if (fields.name.trim().isEmpty) return CalendarIssue.name;
    final short = fields.shortName.trim();
    if (short.isEmpty ||
        short.characters.length > 32 ||
        RegExp(r'[\x00-\x1f\x7f-\x9f\u2028\u2029]').hasMatch(short)) {
      return CalendarIssue.shortName;
    }
    if (SchoolDates.civil(fields.start) == null ||
        SchoolDates.civil(fields.end) == null ||
        fields.start.compareTo(fields.end) > 0) {
      return CalendarIssue.dates;
    }
    if (target.action == CalendarAction.create) return null;
    final year = years[yearFor(target)]!;
    final siblings = forYear(year.id);
    if (target.action == CalendarAction.editYear) {
      return siblings.any(
            (p) =>
                p.start.compareTo(fields.start) < 0 ||
                p.end.compareTo(fields.end) > 0,
          )
          ? CalendarIssue.excludes
          : null;
    }
    if (fields.start.compareTo(year.start) < 0 ||
        fields.end.compareTo(year.end) > 0) {
      return CalendarIssue.outside;
    }
    final period = target.action.period ? record(target) : null;
    if (period?.start == fields.start && period?.end == fields.end) return null;
    if (siblings.any(
      (p) =>
          p.id != period?.id &&
          p.start.compareTo(fields.end) <= 0 &&
          p.end.compareTo(fields.start) >= 0,
    )) {
      return CalendarIssue.overlap;
    }
    return null;
  }
}
