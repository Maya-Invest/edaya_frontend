import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_teacher_next/features/calendar/live_calendar_controller.dart';
import 'package:edaya_teacher_next/features/calendar/teacher_session.dart';
import 'package:edaya_teacher_next/features/context/academic_year_controller.dart';
import 'package:edaya_teacher_next/features/session/live_session_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _lesson = TeacherSession(
  id: 'lesson',
  title: 'Maths',
  kind: 'lesson',
  startsAt: DateTime.utc(2026, 11, 10, 8),
  endsAt: DateTime.utc(2026, 11, 10, 9),
  classGroupId: 'class',
  classLabel: '6e A',
  subjectLabel: 'Maths',
);

class _Calendar extends Fake implements LiveCalendarController {
  @override
  final sessions = LxVar<List<TeacherSession>>([_lesson]);
  @override
  TeacherSession? sessionById(String id) => _lesson;
}

class _Year extends Fake implements AcademicYearController {}

/// Only the register answers. Class and portrait details are optional.
class _Client extends Fake implements api.SchoolClient {
  @override
  api.SchoolClient cancelledBy(Future<void> cancelled) => this;
  int version = 1;
  bool submitted = false;
  int submissions = 0;

  @override
  Future<Map<String, dynamic>> runQuery(
    String name,
    Map<String, dynamic> input,
  ) async {
    expect(name, AttendanceCallCommands.getCall);
    final rows = [
      {'id': 'record', 'studentId': 'pupil', 'status': 'present'},
    ];
    return {
      'version': version,
      'submitted': submitted,
      'students': [
        {'id': 'pupil', 'firstName': 'Awa', 'lastName': 'Koné'},
      ],
      'entries': rows,
      'records': rows,
    };
  }

  @override
  Future<Map<String, dynamic>> runCommand(
    String name,
    Map<String, dynamic> input,
  ) async {
    expect(name, AttendanceCallCommands.submit);
    submissions++;
    submitted = true;
    return {'version': ++version};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<LiveSessionController> open(_Client client) async {
    final scope = LevitTestScope(name: 'roll-call');
    addTearDown(scope.dispose);
    final lesson = scope.put(
      () => LiveSessionController(
        sessionId: 'lesson',
        calendar: _Calendar(),
        academicYear: _Year(),
        schoolClient: () => client,
        outboxStore: InMemoryTeacherOutboxStore(),
      ),
    );
    await lesson.load();
    expect(lesson.attendanceComplete, isTrue);
    return lesson;
  }

  test('a roll call the school received is never reported as failed', () async {
    final client = _Client();
    final lesson = await open(client);
    await lesson.completeAttendance();
    expect(client.submissions, 1);
    expect(lesson.attendanceSubmitted.value, isTrue);
    expect(
      lesson.saveMessage.value,
      isNot(systemL10n().attendanceSubmitFailed),
    );
  });

  test('a register changed elsewhere is read again before sending', () async {
    final client = _Client();
    final lesson = await open(client);
    client.version = 2;
    await lesson.completeAttendance();
    expect(client.submissions, 0);
    expect(lesson.saveMessage.value, systemL10n().rollRegisterChanged);
    await lesson.completeAttendance();
    expect(client.submissions, 1);
    expect(lesson.attendanceSubmitted.value, isTrue);
  });
}
