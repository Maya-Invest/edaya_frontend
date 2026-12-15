import 'dart:math' as math;
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/workspace.dart';

const assessmentKinds = ['quiz', 'homework', 'project', 'other'];
String civilDay(String? value) => value?.split('T').first ?? '';
String submission(Json row) => switch (row['status']) {
  'late' => 'late',
  'met' || 'excused' => 'submitted',
  null when row['score'] is num => 'submitted',
  _ => 'missing',
};

class MarkStatistics {
  MarkStatistics(List<Json> results, num maxScore) {
    final scored = results
        .where(
          (r) =>
              r['score'] is num &&
              r['designation'] != 'absent' &&
              r['designation'] != 'exempt',
        )
        .toList();
    graded = results
        .where(
          (r) =>
              r['score'] is num ||
              r['designation'] == 'absent' ||
              r['designation'] == 'exempt',
        )
        .length;
    final scale = scored
        .map((r) => r['calculation'])
        .whereType<Json>()
        .firstOrNull;
    updating =
        scale != null &&
        scored.any(
          (r) =>
              r['calculation'] == null ||
              r['calculation']['policyRevision'] != scale['policyRevision'] ||
              r['calculation']['scaleId'] != scale['scaleId'],
        );
    maximum = scale?['maximum'] ?? maxScore;
    if (updating || scored.isEmpty) {
      average = null;
      return;
    }
    final sum = scored.fold<num>(
      0,
      (total, r) => total + (r['calculation']?['value'] ?? r['score']),
    );
    final precision = scale?['decimalPlaces'] as int? ?? 2;
    final factor = math.pow(10, precision);
    final scaled = sum / scored.length * factor;
    final adjusted =
        scaled + 2.220446049250313e-16 * math.max(1, scaled.abs()) * 4;
    final rounded = scale?['roundingMode'] == 'truncate'
        ? adjusted.truncate()
        : adjusted.round();
    average = (rounded / factor).toStringAsFixed(precision);
  }
  late final int graded;
  late final bool updating;
  late final num maximum;
  late final String? average;
}

class Assessment {
  Assessment(this.row, this.subject, this.results, this.total);
  final Json row;
  final String subject;
  final List<Json>? results;
  final int total;
  String get id => row['id'];
  String get kind => row['kind'];
  bool get homework => kind == 'homework';
  String get date => civilDay(
    row['startsAt'] ?? row['dueAt'] ?? row['completedAt'] ?? row['endsAt'],
  );
  late final stats = MarkStatistics(results ?? [], row['maxScore']);
  int? get count => results == null
      ? null
      : homework
      ? results!.where((r) => submission(r) == 'submitted').length
      : stats.graded;
  String? get completion => count == null ? null : '$count/$total';
  List<Json> get attachments => rows(row['attachments'] ?? []);
}

class AssessmentBook {
  AssessmentBook(this.group, this.period, Json raw) {
    final subjects = {
      for (final subject in rows(raw['subjectsRaw'])) subject['id']: subject,
    };
    for (final link in rows(raw['classSubjectsRaw'])) {
      final subject = subjects[link['subjectId']];
      if (subject != null &&
          link['classGroupId'] == group.id &&
          subject['academicYearId'] == group.work.yearId &&
          subject['schoolId'] == group.work.schoolId) {
        offerings[link['id']] = {...link, 'name': subject['name']};
      }
    }
    final marks = {
      for (final result in rows(raw['markResults'] ?? []))
        result['assessmentId']: result,
    };
    for (final row in rows(raw['assessmentsRaw'])) {
      if (row['classGroupId'] != group.id || row['periodId'] != period['id']) {
        continue;
      }
      final sheet = marks[row['id']];
      final results = sheet == null
          ? null
          : rows(
              sheet['results'],
            ).where((r) => r['assessmentId'] == row['id']).toList();
      items.add(
        Assessment(
          row,
          offerings[row['classSubjectId']]?['name'] ?? '',
          results,
          sheet?['rosterCount'] ?? raw['classSize'] ?? 0,
        ),
      );
    }
    items.sort((a, b) => b.date.compareTo(a.date));
  }
  final ClassContext group;
  final Json period;
  final offerings = <String, Json>{};
  final items = <Assessment>[];
  static Future<AssessmentBook> load(
    Workspace work,
    String classId,
    Json period,
  ) async {
    final group = await ClassContext.load(work, classId);
    final data = await work.client.getAssessmentEditorContext({
      'classGroupId': classId,
      'periodId': period['id'],
    });
    return AssessmentBook(group, period, data);
  }

  Assessment? find(String? id) => items.where((v) => v.id == id).firstOrNull;
  bool get locked =>
      period['isLocked'] == true ||
      period['lockedAt'] != null ||
      const {'locked', 'closed', 'archived'}.contains(period['status']);
  bool allows(String permission, String subject) =>
      offerings.containsKey(subject) &&
      group.allows(permission, subject: offerings[subject]!['subjectId']);
  bool manages(String id) => !locked && allows('ASSESSMENT_MANAGE', id);
  List<String> get available => offerings.keys
      .where((id) => offerings[id]!['isOffered'] != false && manages(id))
      .toList();
  String dateText(Assessment item, String language) =>
      SchoolDates.displayDate(item.date, language);
}
