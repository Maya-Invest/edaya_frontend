import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/school_time.dart';
import '../context/student_context_controller.dart';
import 'models/attendance_record.dart';
import 'models/calendar_session.dart';
import 'models/logbook_entry.dart';

typedef OccurrenceAssessment = ({
  String title,
  String? description,
  String? instructions,
  double? coefficient,
  double? maxScore,
  Map<String, dynamic>? mark,
});

typedef OccurrenceDetail = ({
  CalendarSession session,
  AttendanceRecord? attendance,
  LogbookEntry? logbook,
  OccurrenceAssessment? assessment,
});

/// Resolves a timetable occurrence by path id and loads attendance + logbook.
class SessionDetailController extends LevitController with LevitTasksMixin {
  SessionDetailController({
    required this.sessionId,
    this.kindHint,
    required StudentContextController studentContext,
    required SchoolClientFactory schoolClient,
  }) : _studentContext = studentContext,
       _schoolClient = schoolClient;

  int _loadGeneration = 0;
  @override
  Future<void> onClose() async {
    _loadGeneration++;
    await super.onClose();
  }

  final String sessionId;
  final String? kindHint;
  final StudentContextController _studentContext;
  final SchoolClientFactory _schoolClient;

  final _detail = LxVar<LxStatus<OccurrenceDetail?>>(
    LxIdle(),
    isSensitive: true,
  );
  late final detail = lxComputed(
    () => _detail.value.valueOrNull,
    isSensitive: true,
  );

  late final loading = lxComputed(() => _detail.value.isWaiting);
  late final errorMessage = lxComputed(
    () => _detail.value.failure(systemL10n().couldNotLoadSessionDetails),
  );

  @override
  void onInit() {
    super.onInit();

    LxWorker(
      lxComputed(() => _studentContext.verifiedSelection, isSensitive: true),
      (_) => loadDetails(),
    );
    unawaited(loadDetails());
  }

  Future<void> loadDetails() async {
    if (isClosed) return;
    final selection = _studentContext.verifiedSelection;
    cancelTask('loadDetails');
    final generation = ++_loadGeneration;
    bool isCurrent() =>
        !isClosed &&
        generation == _loadGeneration &&
        selection == _studentContext.verifiedSelection;
    _detail.value = selection == null ? LxIdle() : LxWaiting();
    if (selection == null) return;
    await runLatestOrNull('loadDetails', (task) async {
      try {
        final data = await _schoolClient()
            .cancelledBy(task.cancelled)
            .getGuardianOccurrenceDetail({
              'studentId': selection.studentId,
              'academicYearId': selection.academicYearId,
              'occurrenceId': sessionId,
              if (const {'lesson', 'assessment'}.contains(kindHint))
                'kind': kindHint,
            });
        task.throwIfCancelled();
        if (!isCurrent()) return;
        final row = data['occurrence'] as Map<String, dynamic>?;
        if (row == null) {
          _detail.value = const LxSuccess(null);
          return;
        }
        if (row['id'] != sessionId) {
          throw const FormatException('Unexpected calendar occurrence');
        }
        final resolved = CalendarSession(
          id: sessionId,
          kind: row['kind'] as String,
          title: row['title'] as String,
          startsAt: atSchool(
            parseApiDateTime(row['startsAt'])!,
            _studentContext.schoolTimeZone.value,
          ),
          endsAt: atSchool(
            parseApiDateTime(row['endsAt'])!,
            _studentContext.schoolTimeZone.value,
          ),

          subjectLabel: row['subjectLabel'] as String?,
          status: row['status'] as String?,
        );
        final record = row['attendance'] as Map<String, dynamic>?;
        final note = row['logbook'] as Map<String, dynamic>?;
        final assessment = row['assessment'] as Map<String, dynamic>?;
        _detail.value = LxSuccess((
          session: resolved,
          attendance: record != null && AttendanceRecord.isSupported(record)
              ? AttendanceRecord.fromJson(record)
              : null,
          logbook: note == null
              ? null
              : LogbookEntry(
                  chapter: resolved.title,

                  content: note['content'] as String,
                  chapters: [
                    for (final chapter
                        in (note['chapters'] as List)
                            .cast<Map<String, dynamic>>())
                      (
                        name:
                            chapter['name'] as String? ??
                            systemL10n().chapterFallback,
                        completed: chapter['completed'] as bool?,
                        notes: chapter['notes'] as String?,
                      ),
                  ],
                ),
          assessment: assessment == null
              ? null
              : (
                  title: resolved.title,
                  description: assessment['description'] as String? ?? '',
                  instructions: '',
                  coefficient: (assessment['coefficient'] as num).toDouble(),
                  maxScore: (assessment['maxScore'] as num).toDouble(),
                  mark: assessment['mark'] as Map<String, dynamic>?,
                ),
        ));
        final planned = await _planned(selection.studentId, resolved);
        task.throwIfCancelled();
        final shown = detail.value;
        if (planned == null || shown == null || !isCurrent()) return;
        _detail.value = LxSuccess((
          session: shown.session.taughtBy(planned.teacherName, planned.room),
          attendance: shown.attendance,
          logbook: shown.logbook,
          assessment: shown.assessment,
        ));
      } on Object catch (error, stack) {
        task.throwIfCancelled();
        if (!isCurrent()) return;
        _detail.value = LxError(error, stack);
      }
    }, metadata: personalTask);
  }

  /// The timetable knows the room and the teacher. The lesson is complete
  /// without them, so a failure stays silent.
  Future<TimetableOccurrence?> _planned(
    String studentId,
    CalendarSession session,
  ) async {
    final day = session.startsAt.toIso8601String().substring(0, 10);
    try {
      final events = await fetchStudentTimetableOccurrences(
        _schoolClient(),
        studentId,
        range: PlanningDateRange(startDate: day, endDate: day),
      );
      return events
          .where((e) => e.id == session.id && e.kind == session.kind)
          .firstOrNull;
    } on Object {
      return null;
    }
  }
}
