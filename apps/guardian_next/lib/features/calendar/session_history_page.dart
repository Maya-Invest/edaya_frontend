import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/guardian_words.dart';
import '../../app/school_time.dart';
import '../../app/when.dart';
import '../../live/runtime.dart';
import '../../mock/mock_store.dart';
import '../context/academic_year_controller.dart';
import '../context/student_context_controller.dart';

/// One past lesson, or a whole-day roll call, with what was recorded.
typedef AttendanceLine = ({
  String? id,
  String title,
  DateTime startsAt,
  DateTime? endsAt,
  String? status,
  String? justification,
  String? reason,
});

class SessionHistoryPage extends StatelessWidget {
  const SessionHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (!prototypeIsLive(context)) {
      final store = context.levit.find<MockStore>();
      return _History(
        lines: [
          for (final record in store.attendance)
            (
              id: null,
              title: record.subject,
              startsAt: record.date,
              endsAt: null,
              status: switch (record.status) {
                'Absent' => 'absent',
                'Retard' => 'late',
                _ => 'present',
              },
              justification: null,
              reason: null,
            ),
        ]..sort((a, b) => b.startsAt.compareTo(a.startsAt)),
      );
    }
    return LWatch(() {
      final student = context.levit.find<StudentContextController>();
      final years = context.levit.find<AcademicYearController>();
      final year = years.years.value
          .where((y) => y['id'] == years.selectedYearId.value)
          .firstOrNull;
      if (year == null || student.activeStudentId == null) {
        return const _History(lines: []);
      }
      return _LiveHistory(
        key: ValueKey((student.activeStudentId, year['id'])),
        studentId: student.activeStudentId!,
        year: year,
      );
    });
  }
}

class _LiveHistory extends LScopedView<SessionHistoryController> {
  const _LiveHistory({super.key, required this.studentId, required this.year});

  final String studentId;
  final Map<String, dynamic> year;

  @override
  void onConfigureScope(LevitScope scope) {
    final client = scope.find<SchoolClientFactory>();
    scope.put<SessionHistoryController>(
      () => SessionHistoryController(
        clock: SchoolClock.of(scope),
        year: year,
        read: (range) => client().runQuery('get-student-session-history', {
          ...range,
          'studentId': studentId,
        }),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, SessionHistoryController controller) {
    final zone = controller.timeZone.value;
    return _History(
      lines: [
        for (final row in controller.entries.value) _line(context, row, zone),
      ],
      busy: controller.busy.value,
      failed: controller.error.value,
      hasMore: controller.hasMore.value,
      onMore: controller.load,
      onRefresh: controller.refresh,
    );
  }

  AttendanceLine _line(
    BuildContext context,
    Map<String, dynamic> row,
    String zone,
  ) {
    final daily = row['kind'] == 'daily';
    final start = DateTime.parse(row['startsAt'] as String);
    final record = row['attendance'] as Map?;
    return (
      id: daily ? null : row['id'] as String,
      title: daily
          ? context.tr.dailyAttendance
          : '${row['subjectLabel'] ?? row['title']}',
      startsAt: daily ? calendarDay(start) : atSchool(start, zone),
      endsAt: daily
          ? null
          : atSchool(DateTime.parse(row['endsAt'] as String), zone),
      status: record?['status'] as String?,
      justification: switch (record?['justificationStatus']) {
        'excused' => context.tr.rollExcused,
        'pending' => context.tr.workspaceJustificationPending,
        'rejected' => context.tr.workspaceJustificationRejected,
        _ => null,
      },
      reason: record?['reason'] as String?,
    );
  }
}

/// Past days, newest first. A family usually looks for what went wrong, so
/// absences and late arrivals can be shown alone.
class _History extends StatefulWidget {
  const _History({
    required this.lines,
    this.busy = false,
    this.failed = false,
    this.hasMore = false,
    this.onMore,
    this.onRefresh,
  });

  final List<AttendanceLine> lines;
  final bool busy, failed, hasMore;
  final VoidCallback? onMore;
  final Future<void> Function()? onRefresh;

  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  bool exceptions = false;

  @override
  Widget build(BuildContext context) {
    bool exception(AttendanceLine line) =>
        line.status == 'absent' || line.status == 'late';
    final absent = widget.lines.where((l) => l.status == 'absent').length;
    final late = widget.lines.where((l) => l.status == 'late').length;
    // Older days may hold more.
    final count = '${absent + late}${widget.hasMore ? '+' : ''}';
    final shown = exceptions
        ? widget.lines.where(exception).toList()
        : widget.lines;
    final days = <DateTime, List<AttendanceLine>>{};
    for (final line in shown) {
      final at = line.startsAt;
      days
          .putIfAbsent(DateTime.utc(at.year, at.month, at.day), () => [])
          .add(line);
    }
    return MobilePage(
      storageKey: const PageStorageKey('attendance'),
      onRefresh: widget.onRefresh,
      top: MobileChoices<bool>(
        values: const [false, true],
        selected: exceptions,
        labelOf: (only) => only
            ? words(
                context,
                'Absences et retards · $count',
                'Absent or late · $count',
              )
            : words(context, 'Tous les cours', 'All lessons'),
        onSelected: (only) => setState(() => exceptions = only),
      ),
      children: [
        for (final MapEntry(key: day, value: lines) in days.entries) ...[
          MobileSectionTitle(
            title: toBeginningOfSentenceCase(
              DateFormat.MMMMEEEEd(context.localeTag).format(day),
            ),
          ),
          MobileRows(
            children: [for (final line in lines) _AttendanceRow(line)],
          ),
          const SizedBox(height: 20),
        ],
        if (widget.failed)
          MobileNote(
            icon: Icons.cloud_off_outlined,
            text: words(
              context,
              'Les présences sont indisponibles.',
              'Attendance is unavailable.',
            ),
            action: context.tr.retry,
            onAction: widget.onMore,
          )
        else if (days.isEmpty && !widget.busy)
          MobileNote(
            icon: Icons.how_to_reg_outlined,
            tone: exceptions ? MobileTone.success : MobileTone.neutral,
            text: exceptions
                ? words(
                    context,
                    'Aucune absence ni retard sur la période affichée.',
                    'No absence or late arrival in the days shown.',
                  )
                : context.tr.workspaceNoHistory,
          ),
        if (widget.busy) const LinearProgressIndicator(),
        if (widget.hasMore && !widget.busy && !widget.failed) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: widget.onMore,
            child: Text(context.tr.workspaceLoadOlder),
          ),
        ],
      ],
    );
  }
}

class _AttendanceRow extends StatelessWidget {
  const _AttendanceRow(this.line);

  final AttendanceLine line;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final (icon, color, tone, label) = switch (line.status) {
      'present' => (
        Icons.check_circle_outline,
        colors.ok,
        null,
        context.tr.attendancePresent,
      ),
      'absent' => (
        Icons.cancel_outlined,
        colors.danger,
        MobileTone.error,
        context.tr.attendanceAbsent,
      ),
      'late' => (
        Icons.schedule,
        colors.warn,
        MobileTone.warning,
        context.tr.attendanceLate,
      ),
      _ => (
        Icons.radio_button_unchecked,
        colors.neutral,
        null,
        context.tr.workspaceNotRecorded,
      ),
    };
    final end = line.endsAt;
    return MobileRow(
      leading: Icon(icon, size: 22, color: color),
      title: line.title,
      subtitle: [
        if (end != null) hoursText(context, line.startsAt, end),
        // The usual case stays quiet; the exceptions get a coloured label.
        if (tone == null) label,
        ?line.justification,
        ?line.reason,
      ].join(' · '),
      trailing: tone == null
          ? null
          : MobileStatus(icon: icon, tone: tone, label: label),
      onTap: line.id == null
          ? null
          : () => context.push(
              '/session/${Uri.encodeComponent(line.id!)}?history=true',
            ),
    );
  }
}
