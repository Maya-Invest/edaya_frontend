import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/workspace.dart';

/// The server enforces school-wide read and write grants independently.
enum ImportKind {
  disciplines('academic_disciplines', 'ACADEMIC_CATALOG_MANAGE'),
  placements('placement_statuses', 'ACADEMIC_CATALOG_MANAGE'),
  classes('classes', 'SCHOOL_CONFIGURE'),
  subjects('subjects', 'ACADEMIC_PROGRAM_MANAGE'),
  students('students', 'STUDENT_CREATE'),
  guardians('guardians', 'PARENT_MANAGE'),
  teachers('teachers', 'ACCESS_CONTROL_MANAGE'),
  staff('staff', 'STAFF_MANAGE'),
  links('guardian_relationships', 'PARENT_MANAGE'),
  offerings('class_offerings', 'ACADEMIC_PROGRAM_MANAGE'),
  assignments('teacher_assignments', 'ACCESS_CONTROL_MANAGE'),
  chapters('chapters', 'ACADEMIC_PROGRAM_MANAGE'),
  billing('billing', 'PAYMENT_RECORD'),
  payments('payments', 'PAYMENT_RECORD');

  const ImportKind(this.key, this.grant);
  final String key, grant;
  static ImportKind? parse(Object? value) =>
      values.where((k) => k.key == value).firstOrNull;
  bool allowed(Workspace work) {
    bool school(String p) =>
        work.scopes(p).whereType<SchoolGrantScope>().isNotEmpty;
    if (this == students) {
      return school('STUDENT_MANAGE') ||
          school(grant) && school('STUDENT_READ');
    }
    return school(grant);
  }

  static List<ImportKind> allowedFor(Workspace work) =>
      values.where((k) => k.allowed(work)).toList();
}

const importSteps = ['settings', 'files', 'preview', 'execution', 'history'];
const importStates = [
  'draft',
  'validated',
  'running',
  'completed',
  'cancelled',
];
const importOutcomes = [
  'pending',
  'created',
  'updated',
  'skipped',
  'unchanged',
  'cancelled',
  'blocked',
  'dependency_blocked',
  'failed',
];
const importModes = ['S', 'M', 'O'];
