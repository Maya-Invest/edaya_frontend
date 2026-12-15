import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/workspace.dart';

import 'academic_catalog.dart';

typedef CalendarResult = ({String? year, bool incomplete});

List<SchoolTerm> defaultTerms(String start, String end) {
  final first = SchoolDates.civil(start)!;
  final days = SchoolDates.civil(end)!.difference(first).inDays + 1;
  if (days >= 3) {
    return SchoolDates.template(
      'trimester',
      start,
      end,
      parseDay: SchoolDates.civil,
    );
  }
  return [
    for (var i = 0; i < days; i++)
      (
        label: 'Trimestre ${i + 1}',
        start: SchoolDates.iso(first.add(Duration(days: i))),
        end: SchoolDates.iso(first.add(Duration(days: i))),
      ),
  ];
}

class AcademicCalendarService {
  AcademicCalendarService(this.work, this.current, this.id);
  final Workspace work;
  final bool Function() current;
  final String Function() id;

  Future<CalendarResult> commit(
    AcademicCatalog catalog,
    CalendarTarget target,
    CalendarFields fields,
  ) async {
    final action = target.action;
    void guard() {
      if (!current() || !work.can(action.permission)) {
        throw CalendarIssue.denied;
      }
    }

    guard();
    final issue = catalog.validate(target, fields);
    if (issue != null) throw issue;
    final api = work.client;
    final key = target.id;
    Json values([CalendarRecord? row]) => {
      'name': fields.name.trim(),
      'shortName': fields.shortName.trim(),
      'startDate': row?.start == fields.start
          ? row!.data['startDate']
          : fields.start,
      'endDate': row?.end == fields.end ? row!.data['endDate'] : fields.end,
    };
    final parent = catalog.yearFor(target);
    switch (action) {
      case CalendarAction.create:
        final year = id();
        final created = await api.createAcademicYear({
          'id': year,
          'schoolId': work.schoolId,
          ...values(),
        });
        if (created['schoolId'] != work.schoolId || created['id'] != year) {
          throw CalendarIssue.unavailable;
        }
        try {
          for (final term in defaultTerms(fields.start, fields.end)) {
            guard();
            await api.createAcademicPeriod({
              'id': id(),
              'schoolId': work.schoolId,
              'academicYearId': year,
              'name': term.label,
              'type': 'trimester',
              'isPublished': false,
              'startDate': term.start,
              'endDate': term.end,
            });
          }
        } catch (_) {
          // The year is already committed. Show it for repair without replaying creation.
          return (year: year, incomplete: true);
        }
        return (year: year, incomplete: false);
      case CalendarAction.createPeriod:
        await api.createAcademicPeriod({
          ...values(),
          'id': id(),
          'schoolId': work.schoolId,
          'academicYearId': key,
          'type': fields.type,
          'isPublished': false,
        });
      case CalendarAction.editYear:
      case CalendarAction.editPeriod:
        final resource = action.period
            ? api.academicPeriods
            : api.academicYears;
        final raw = await resource.get(key!);
        guard();
        if (raw['schoolId'] != work.schoolId ||
            raw['id'] != key ||
            (action.period && raw['academicYearId'] != parent)) {
          throw CalendarIssue.unavailable;
        }
        final fresh = CalendarRecord(raw);
        final snapshot = catalog.record(target)!;
        if (fresh.fields != snapshot.fields ||
            fresh.status != snapshot.status) {
          throw CalendarIssue.conflict;
        }
        await resource.save({
          ...raw,
          ...values(fresh),
          if (action.period) 'type': fields.type,
        });
      case CalendarAction.publishYear:
        await api.publishAcademicYear({'academicYearId': key});
      case CalendarAction.archiveYear:
        await api.archiveAcademicYear({'academicYearId': key});
      case CalendarAction.publishPeriod:
        await api.publishAcademicPeriod({'academicPeriodId': key});
      case CalendarAction.deleteYear:
        await api.academicYears.delete(id: key!);
      case CalendarAction.deletePeriod:
        await api.academicPeriods.delete(id: key!);
    }
    return (
      year: action == CalendarAction.deleteYear ? null : parent,
      incomplete: false,
    );
  }
}
