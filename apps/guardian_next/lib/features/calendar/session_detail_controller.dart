import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/school_time.dart';
import '../context/student_context_controller.dart';
import '../context/academic_year_controller.dart';
import 'models/attendance_record.dart';
import 'models/calendar_session.dart';
import 'models/logbook_entry.dart';

/// Resolves a timetable occurrence by path id and loads attendance + logbook.
class SessionDetailController extends LevitController with LevitTasksMixin {
  SessionDetailController({
    required this.sessionId,
    this.kindHint,
    required this.academicYear,
    required StudentContextController studentContext,
    required SchoolClientFactory schoolClient,
  }) : _studentContext = studentContext,
       _schoolClient = schoolClient;

  int _loadGeneration = 0;
  final AcademicYearController academicYear;
  GuardianPupilSelection? _selection;
  Completer<void>? _abort;

  @override
  Future<void> onClose() async {
    _loadGeneration++;
    _abort?.complete();
    await super.onClose();
  }

  final String sessionId;
  final String? kindHint;
  final StudentContextController _studentContext;
  final SchoolClientFactory _schoolClient;

  final _session = LxVar<CalendarSession?>(null);
  late final session = _session.asReadable;
  final _attendance = LxVar<AttendanceRecord?>(null);
  late final attendance = _attendance.asReadable;
  final _logbook = LxVar<LogbookEntry?>(null);
  late final logbook = _logbook.asReadable;
  final _assessmentTitle = LxVar<String?>(null);
  late final assessmentTitle = _assessmentTitle.asReadable;
  final _assessmentDescription = LxVar<String?>(null);
  late final assessmentDescription = _assessmentDescription.asReadable;
  final _assessmentInstructions = LxVar<String?>(null);
  late final assessmentInstructions = _assessmentInstructions.asReadable;
  final _assessmentMark = LxVar<Map<String, dynamic>?>(null);
  late final assessmentMark = _assessmentMark.asReadable;
  final _assessmentMaxScore = LxVar<double?>(null);
  late final assessmentMaxScore = _assessmentMaxScore.asReadable;
  final _assessmentCoefficient = LxVar<double?>(null);
  late final assessmentCoefficient = _assessmentCoefficient.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;

  @override
  void onInit() {
    super.onInit();

    for (final stream in [
      _studentContext.activeStudent.stream,
      _studentContext.isLoading.stream,
      academicYear.selectedYearId.stream,
    ]) {
      own(stream.listen((_) => unawaited(_onSelection())));
    }
    unawaited(_onSelection());
  }

  Future<void> _onSelection() async {
    if (_selection != _studentContext.verifiedSelection) await loadDetails();
  }

  Future<void> loadDetails() async {
    if (isClosed) return;
    final selection = _studentContext.verifiedSelection;
    _selection = selection;
    _abort?.complete();
    _abort = null;
    final generation = ++_loadGeneration;
    bool isCurrent() =>
        !isClosed &&
        generation == _loadGeneration &&
        selection == _studentContext.verifiedSelection;
    _session.value = null;
    _attendance.value = null;
    _logbook.value = null;
    _assessmentTitle.value = null;
    _assessmentDescription.value = null;
    _assessmentInstructions.value = null;
    _assessmentMark.value = null;
    _assessmentMaxScore.value = null;
    _assessmentCoefficient.value = null;
    _errorMessage.value = '';
    if (selection == null) return;
    final abort = _abort = Completer<void>();
    await runLatestOrNull('loadDetails', (task) async {
      try {
        final data = await _schoolClient().getGuardianOccurrenceDetail({
          'studentId': selection.studentId,
          'academicYearId': selection.academicYearId,
          'occurrenceId': sessionId,
          if (const {'lesson', 'assessment'}.contains(kindHint))
            'kind': kindHint,
        }, abortTrigger: abort.future);
        task.throwIfCancelled();
        if (!isCurrent()) return;
        final row = data['occurrence'] as Map<String, dynamic>?;
        if (row == null) {
          _errorMessage.value = systemL10n().sessionNotFound;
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
          classSubjectId: row['classSubjectId'] as String?,
          subjectLabel: row['subjectLabel'] as String?,
          status: row['status'] as String?,
        );
        final record = row['attendance'] as Map<String, dynamic>?;
        final note = row['logbook'] as Map<String, dynamic>?;
        final assessment = row['assessment'] as Map<String, dynamic>?;
        if (record != null && AttendanceRecord.isSupported(record))
          _attendance.value = AttendanceRecord.fromJson(record);
        if (note != null) {
          _logbook.value = LogbookEntry(
            id: sessionId,
            chapter: resolved.title,
            date: resolved.startsAt,
            content: note['content'] as String,
            chapters: [
              for (final chapter
                  in (note['chapters'] as List).cast<Map<String, dynamic>>())
                (
                  name:
                      chapter['name'] as String? ??
                      systemL10n().chapterFallback,
                  completed: chapter['completed'] as bool?,
                  notes: chapter['notes'] as String?,
                ),
            ],
          );
        }
        if (assessment != null) {
          _assessmentTitle.value = resolved.title;
          _assessmentDescription.value =
              assessment['description'] as String? ?? '';
          _assessmentInstructions.value = '';
          _assessmentMaxScore.value = (assessment['maxScore'] as num)
              .toDouble();
          _assessmentCoefficient.value = (assessment['coefficient'] as num)
              .toDouble();
          _assessmentMark.value = assessment['mark'] as Map<String, dynamic>?;
        }
        _session.value = resolved;
      } on Object catch (error) {
        if (!isCurrent()) return;
        _errorMessage.value = systemL10n().couldNotLoadSessionDetails(
          error.toString(),
        );
      } finally {
        if (identical(_abort, abort)) _abort = null;
      }
    });
  }
}

class AttendanceListController extends LevitController with LevitTasksMixin {
  AttendanceListController({
    required StudentContextController studentContext,
    required SchoolClientFactory schoolClient,
  }) : _studentContext = studentContext,
       _schoolClient = schoolClient;

  final StudentContextController _studentContext;
  final SchoolClientFactory _schoolClient;

  final _records = LxVar<List<AttendanceRecord>>(const []);
  late final records = _records.asReadable;
  final _sessionTitles = LxVar<Map<String, String>>(const {});
  late final sessionTitles = _sessionTitles.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;

  @override
  void onInit() {
    super.onInit();

    unawaited(loadAttendance());
  }

  /// The sheets of [rows], by id. A sheet the family cannot read falls back
  /// to what its id encodes.
  Future<Map<String, Map<String, dynamic>>> _attendanceSheets(
    api.SchoolClient client,
    List<Map<String, dynamic>> rows,
  ) async {
    final ids = rows
        .map((row) => row['sheetId'])
        .whereType<String>()
        .toSet()
        .toList();
    if (ids.isEmpty) return const {};
    try {
      final sheets = await client.attendanceSheets.listAll(entitiesByIds(ids));
      return {for (final sheet in sheets) sheet['id'] as String: sheet};
    } on Object {
      return const {};
    }
  }

  Future<void> loadAttendance() async {
    final studentId = _studentContext.activeStudentId;
    if (studentId == null) {
      return;
    }

    await runLatestOrNull('load-attendance-list', (task) async {
      try {
        final client = _schoolClient();
        final rows = await client.attendance.listAll(studentScope(studentId));
        task.throwIfCancelled();
        final sheets = await _attendanceSheets(client, rows);
        task.throwIfCancelled();
        final parsed =
            rows
                .where(AttendanceRecord.isSupported)
                .map(
                  (row) => AttendanceRecord.fromJson(
                    row,
                    sheet: sheets[row['sheetId']],
                  ),
                )
                .toList()
              ..sort((a, b) => b.date.compareTo(a.date));
        _records.value = parsed;

        final sessionIds = parsed.map((record) => record.occurrenceId).toSet();
        final titles = <String, String>{};
        for (final occurrenceId in sessionIds) {
          final record = parsed.firstWhere(
            (entry) => entry.occurrenceId == occurrenceId,
          );
          try {
            titles[occurrenceId] = await _resolveOccurrenceTitle(
              client,
              occurrenceId: occurrenceId,
              kind: record.occurrenceKind,
            );
            task.throwIfCancelled();
          } on Object {
            titles[occurrenceId] = occurrenceId;
          }
        }
        _sessionTitles.value = titles;
      } on Object catch (error) {
        _errorMessage.value = systemL10n().couldNotLoadAttendance(
          error.toString(),
        );
        _records.value = const [];
      }
    });
  }
}

/// alias used by attendance_page.dart.
typedef AttendanceController = AttendanceListController;

Future<String> _resolveOccurrenceTitle(
  api.SchoolClient client, {
  required String occurrenceId,
  required String kind,
}) async {
  switch (kind) {
    case 'daily':
      return systemL10n().dailyAttendance;
    case 'assessment':
      final assessment = await client.assessments.get(occurrenceId);
      return assessment['title'] as String? ?? occurrenceId;
    case 'lesson':
      try {
        final session = await client.lessonSessions.get(occurrenceId);
        return session['displayLabel'] as String? ??
            session['title'] as String? ??
            occurrenceId;
      } on api.ApiError catch (error) {
        if (error.status != 404) rethrow;
      }
      return occurrenceId;
    default:
      return occurrenceId;
  }
}
