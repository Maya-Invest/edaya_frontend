import 'package:edaya_api_client/edaya_api_client.dart';
import 'portal_session.dart';

String fixtureId(String kind) =>
    'ui-$kind-${DateTime.now().microsecondsSinceEpoch}';

/// Mutable records belong to one scenario. Only school/catalog records are shared.
Future<Map<String, dynamic>> createReportCardFixture(
  PortalSession owner, {
  required String classGroupId,
  required String academicYearId,
}) async {
  final client = owner.schoolClient;
  final templates = await client.results.list({'classGroupId': classGroupId});
  if (templates.isEmpty) {
    throw StateError('Required report-card definition fixture missing');
  }
  final template = templates.first;
  // Grade periods cannot overlap. Use a new pupil in the existing class and period.
  final studentId = fixtureId('report-student');
  await client.registerStudent({
    'requestId': fixtureId('register-report-student'),
    'id': studentId,
    'schoolId': (await client.effectiveGrants()).schoolId,
    'firstName': 'Test',
    'lastName': studentId,
    'sendAccountInvitation': false,
  });
  await client.enrollStudent({
    'id': fixtureId('report-enrollment'),
    'classGroupId': classGroupId,
    'studentId': studentId,
    'enrolledAt': DateTime.utc(2026, 9, 1).toIso8601String(),
  });
  final periodId = template['periodId'] as String;
  return client.generateReportCardResult({
    'id': fixtureId('report'),
    'studentId': studentId,
    'periodId': periodId,
    if (template['reportCardDefinitionId'] != null)
      'reportCardDefinitionId': template['reportCardDefinitionId'],
    'generatedAt': DateTime.now().toUtc().toIso8601String(),
  });
}

Future<Map<String, dynamic>> createFeedbackFixture(
  PortalSession owner, {
  required String teacherId,
  required String classGroupId,
  required String academicYearId,
  Iterable<String> additionalClassGroupIds = const [],
}) async {
  final client = owner.schoolClient;
  final assignments = await client.teacherAssignments.list({
    'teacherId': teacherId,
    'kind': 'subject',
    'academicYearId': academicYearId,
  });
  final subjects = await client.classSubjects.list({
    'classGroupId': classGroupId,
  });
  final assignment = assignments
      .where(
        (row) =>
            subjects.any((subject) => subject['id'] == row['classSubjectId']),
      )
      .firstOrNull;
  if (assignment == null) {
    throw StateError('Required feedback teacher assignment missing');
  }
  final periods = await client.academicPeriods.list({
    'academicYearId': academicYearId,
  });
  if (periods.isEmpty) throw StateError('Required academic period missing');
  final periodId = periods.last['id'] as String;
  final id = fixtureId('feedback');
  final options = await client.getStaffFeedbackOptions({
    'academicYearId': academicYearId,
  });
  final template = (options['templates'] as List).firstWhere(
    (t) => t['isDefault'] == true,
  );
  await client.runCommand('create-family-feedback-campaign', {
    'requestId': fixtureId('create'),
    'id': id,
    'academicYearId': academicYearId,
    'academicPeriodId': periodId,
    'title': id,
    'classGroupIds': {classGroupId, ...additionalClassGroupIds}.toList(),
    'templateId': template['id'],
  });
  await client.runCommand('open-family-feedback-campaign', {
    'requestId': fixtureId('open'),
    'id': id,
  });
  final review = await client.runQuery('get-family-feedback-aggregate-review', {
    'campaignId': id,
  });
  final targets = (review['targets'] as List).cast<Map>();
  final target = targets.firstWhere(
    (row) =>
        row['teacherId'] == teacherId &&
        row['classSubjectId'] == assignment['classSubjectId'],
  );
  return {
    'id': id,
    'classGroupId': classGroupId,
    'targetId': target['targetId'],
  };
}

/// Release the assignment/period slot without reusing another scenario's data.
Future<void> disposeFeedbackFixture(PortalSession owner, String id) async {
  if (!id.startsWith('ui-feedback-')) throw ArgumentError('Not a test fixture');
  final campaign = await owner.schoolClient.runQuery(
    'get-family-feedback-campaign',
    {'id': id},
  );
  if (campaign['status'] == 'archived') return;
  final command = ['published', 'cancelled'].contains(campaign['status'])
      ? 'archive-family-feedback-campaign'
      : 'cancel-family-feedback-campaign';
  await owner.schoolClient.runCommand(command, {
    'id': id,
    'requestId': fixtureId('feedback-cleanup'),
  });
}

Future<Map<String, dynamic>> createInboxFixture(
  PortalSession owner, {
  required String subjectId,
  required String actorId,
  required String actorKind,
  SchoolClient? recipientClient,
  String? classGroupId,
}) async {
  final grants = await owner.schoolClient.effectiveGrants();
  final id = fixtureId('message');
  await owner.schoolClient.createAnnouncement({
    'id': id,
    'schoolId': grants.schoolId,
    'title': id,
    'content': 'Integration message body',
    'status': 'draft',
  });
  await owner.schoolClient.addTarget({
    'id': '$id-target',
    'announcementId': id,
    if (classGroupId != null) ...{
      'targetKind': 'class_group',
      'targetId': classGroupId,
    } else ...{
      'targetKind': actorKind == 'teacher' ? 'school' : actorKind,
      if (actorKind != 'teacher') 'targetId': actorId,
    },
  });
  await owner.schoolClient.publishAnnouncement({'announcementId': id});
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  var retries = 0;
  while (DateTime.now().isBefore(deadline)) {
    // A staff read enumerates the whole school's deliveries before filtering.
    // Use the recipient's own history when the journey has an active session.
    final List<Map<String, dynamic>> rows;
    try {
      rows = await (recipientClient ?? owner.schoolClient).messageDeliveries
          .list({'announcementId': id, 'subjectId': subjectId});
    } on ApiError catch (error) {
      // The first read can race notification dispatch. Only repeat the
      // fixture lookup, never publish again or replay the app's read command.
      if (recipientClient == null || error.status != 500 || retries >= 2)
        rethrow;
      retries++;
      await Future<void>.delayed(Duration(milliseconds: 250 * retries));
      continue;
    }
    final matched = rows.where(
      (row) =>
          row['recipientKind'] == actorKind && row['recipientId'] == actorId,
    );
    if (matched.isNotEmpty) return matched.single;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw StateError('Required unread message delivery was not materialized');
}

var _lessonSlot = DateTime.now().millisecondsSinceEpoch;

/// A lesson of its own for one scenario, on the same day and class subject as
/// [like]. Lessons are created by the timetable, not by a generic save: this
/// saves a one-off schedule and materializes it. Each call takes another
/// five-minute evening slot, so fixtures in one run do not collide.
/// Materialization names the subject's assigned teachers on the lesson, so it
/// is on their timetables.
Future<Map<String, dynamic>> createLessonFixture(
  PortalSession owner,
  Map<String, dynamic> like,
) async {
  final client = owner.schoolClient;
  final scheduleId = fixtureId('lesson-schedule');
  final start = 18 * 60 + (_lessonSlot++ % 60) * 5;
  String time(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutes % 60).toString().padLeft(2, '0')}';
  await client.saveSchedule({
    'schedule': {
      'id': scheduleId,
      'schoolId': like['schoolId'],
      'classGroupId': like['classGroupId'],
      'scheduleKind': 'lesson',
      'classSubjectId': like['classSubjectId'],
      'title': scheduleId,
      'isRecurring': false,
      'specificDate': (like['startsAt'] as String).substring(0, 10),
      'startTime': time(start),
      'endTime': time(start + 5),
    },
    'materialize': true,
  });
  final lessons = await client.lessonSessions.list({'scheduleId': scheduleId});
  if (lessons.length != 1) {
    throw StateError(
      'Schedule $scheduleId materialized ${lessons.length} lessons, expected 1',
    );
  }
  final id = lessons.single['id'] as String;
  // Scenarios find their lesson on screen by its label.
  await client.updateLessonSession({'lessonSessionId': id, 'displayLabel': id});
  return client.lessonSessions.get(id);
}
