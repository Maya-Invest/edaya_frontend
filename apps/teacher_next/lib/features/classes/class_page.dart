import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart' hide PersonAvatar;
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/search_text.dart';
import '../../app/teacher_page.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import '../../design/components/person_avatar.dart';
import '../calendar/teacher_session.dart';
import '../context/academic_year_controller.dart';
import '../context/teacher_context_controller.dart';
import '../home/home_task_row.dart';
import '../home/home_tasks.dart';
import '../home/home_work_controller.dart';
import 'live_roster_controller.dart';

/// Everything about one class: what comes next, what is left to finish, its
/// marks, programme and reports, then its pupils.
class ClassPage extends StatelessWidget {
  const ClassPage({super.key, required this.classId});

  final String classId;

  @override
  Widget build(BuildContext context) {
    final teacher = context.levit.find<TeacherContextController>();
    return LWatch(() {
      final options = teacher.assignments.value
          .where((a) => a.classGroupId == classId)
          .toList();
      final active =
          options
              .where((a) => a.id == teacher.activeAssignmentId.value)
              .firstOrNull ??
          options.firstOrNull;
      if (active == null) {
        return TeacherPage(
          title: context.tr.classLabel,
          child: MobilePage(
            children: [
              if (teacher.isLoading.value || !teacher.confirmedNoAssignments)
                const Center(child: CircularProgressIndicator())
              else
                MobileNote(
                  icon: Icons.lock_outline,
                  text: context.tr.noAssignedClasses,
                ),
            ],
          ),
        );
      }
      return TeacherPage(
        title: active.classLabel,
        subtitle: [
          if (active.classSubjectId != null) active.subjectLabel,
          if (active.isHomeroom) context.tr.homeroomTeacher,
        ].join(' · '),
        aboutClass: true,
        child: _ClassView(
          key: ValueKey((classId, active.id)),
          classId: classId,
          option: active,
          options: options,
        ),
      );
    });
  }
}

class _ClassView extends LScopedView<LiveRosterController> {
  const _ClassView({
    super.key,
    required this.classId,
    required this.option,
    required this.options,
  });

  final String classId;
  final TeacherAssignmentOption option;
  final List<TeacherAssignmentOption> options;

  @override
  void onConfigureScope(LevitScope scope) => scope.put<LiveRosterController>(
    () => LiveRosterController(
      classGroupId: classId,
      academicYear: scope.find<AcademicYearController>(),
      teacherContext: scope.find<TeacherContextController>(),
      schoolClient: scope.find<SchoolClientFactory>(),
    ),
  );

  @override
  Widget buildView(BuildContext context, LiveRosterController controller) =>
      _ClassBody(
        roster: controller,
        work: context.levit.find<HomeWorkController>(),
        teacher: context.levit.find<TeacherContextController>(),
        option: option,
        options: options,
      );
}

class _ClassBody extends StatefulWidget {
  const _ClassBody({
    required this.roster,
    required this.work,
    required this.teacher,
    required this.option,
    required this.options,
  });

  final LiveRosterController roster;
  final HomeWorkController work;
  final TeacherContextController teacher;
  final TeacherAssignmentOption option;
  final List<TeacherAssignmentOption> options;

  @override
  State<_ClassBody> createState() => _ClassBodyState();
}

class _ClassBodyState extends State<_ClassBody> {
  bool _current = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) != false;
    // The figures are read again whenever the page comes back in front.
    if (current && !_current) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.teacher.activeAssignmentId.value != widget.option.id) {
          unawaited(widget.teacher.selectAssignment(widget.option.id));
        }
        unawaited(widget.work.load());
      });
    }
    _current = current;
  }

  String get _path =>
      '/classes/${Uri.encodeComponent(widget.option.classGroupId)}';

  void _open(String location) =>
      openForClass(context, widget.option.id, location);

  @override
  Widget build(BuildContext context) => LWatch(() {
    final work = widget.work, teacher = widget.teacher;
    final option = widget.option;
    final now = work.schoolNow();
    final tasks = work.tasksOf(option);
    return MobilePage(
      storageKey: PageStorageKey(('class', option.id)),
      onRefresh: () => Future.wait([work.load(), widget.roster.load()]),
      top: _top(context, now),
      children: [
        if (tasks.isNotEmpty) ...[
          MobileSection(
            title: words(context, 'À terminer', 'To finish'),
            child: MobileRows(
              children: [
                for (final task in tasks)
                  HomeTaskRow(
                    task: task,
                    now: now,
                    schoolTime: teacher.schoolTime,
                    named: false,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        MobileTiles(children: _tiles(context, tasks)),
        const SizedBox(height: 12),
        MobileRows(
          children: [
            MobileRow(
              icon: Icons.report_outlined,
              title: context.tr.workflowDiscipline,
              onTap: () => _open('/incidents'),
            ),
            if (option.classSubjectId != null)
              MobileRow(
                icon: Icons.reviews_outlined,
                title: context.tr.teacherTaskFamilyFeedback,
                onTap: () => _open('/evaluations/avis'),
              ),
            MobileRow(
              icon: Icons.edit_outlined,
              title: words(
                context,
                'Écrire à une famille',
                'Write to a family',
              ),
              onTap: () => _open(
                '/inbox/new?class=${Uri.encodeQueryComponent(option.classGroupId)}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _Pupils(roster: widget.roster, path: _path),
      ],
    );
  });

  Widget _top(BuildContext context, DateTime now) {
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    final option = widget.option;
    final next = widget.work.ahead.value
        .where((s) => _concerns(s, option))
        .firstOrNull;
    final start = next == null
        ? null
        : widget.teacher.schoolTime(next.startsAt);
    return MobileOnFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (widget.options.length > 1)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final other in widget.options)
                  ChoiceChip(
                    label: Text(other.subjectLabel),
                    selected: other.id == option.id,
                    onSelected: (_) =>
                        unawaited(widget.teacher.selectAssignment(other.id)),
                  ),
              ],
            ),
          if (start != null)
            Semantics(
              container: true,
              button: true,
              child: InkWell(
                key: const ValueKey('class-next-lesson'),
                borderRadius: BorderRadius.circular(MobileCorner.surface),
                onTap: () => _open('/session/${Uri.encodeComponent(next.id)}'),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            words(context, 'Prochain cours', 'Next lesson'),
                            style: text.labelLarge?.copyWith(
                              color: colors.frameAccent,
                            ),
                          ),
                          const SizedBox(height: 2),
                          MobileDisplay(
                            child: Text(
                              words(
                                context,
                                '${toBeginningOfSentence(distanceText(context, start, now))} à ${clockText(context, start)}',
                                '${toBeginningOfSentence(distanceText(context, start, now))} at ${clockText(context, start)}',
                              ),
                              style: text.titleLarge?.copyWith(
                                fontSize: MobileText.title,
                                color: colors.onFrame,
                              ),
                            ),
                          ),
                          if (next!.title.isNotEmpty &&
                              next.title != next.subjectLabel)
                            Text(
                              next.title,
                              style: text.bodyMedium?.copyWith(
                                color: colors.onFrameMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: colors.onFrameMuted),
                  ],
                ),
              ),
            )
          else
            Text(
              widget.work.read.value
                  ? words(
                      context,
                      'Aucun cours prévu cette semaine',
                      'No lesson planned this week',
                    )
                  : words(context, 'Chargement…', 'Loading…'),
              style: text.bodyLarge?.copyWith(color: colors.onFrameMuted),
            ),
        ],
      ),
    );
  }

  List<Widget> _tiles(BuildContext context, List<HomeTask> tasks) {
    final option = widget.option, work = widget.work;
    int count(HomeTaskKind kind) => tasks
        .where((task) => task.kind == kind)
        .fold(0, (sum, task) => sum + task.count);
    final drafts = count(HomeTaskKind.marks);
    final comments = count(HomeTaskKind.reports);
    final progress = work.progress.value[option.classSubjectId];
    final register = work.registers.value
        .where((r) => r.id == option.classGroupId)
        .firstOrNull;
    return [
      if (option.classSubjectId != null) ...[
        MobileTile(
          key: const ValueKey('class-marks'),
          icon: Icons.grading_outlined,
          label: words(context, 'Notes', 'Marks'),
          attention: drafts > 0,
          figure: drafts > 0 ? '$drafts' : null,
          caption: drafts > 0
              ? words(context, 'à soumettre', 'to submit')
              : words(
                  context,
                  'Évaluations et moyennes',
                  'Assessments and averages',
                ),
          onTap: () => _open('/evaluations'),
        ),
        MobileTile(
          key: const ValueKey('class-progress'),
          icon: Icons.route_outlined,
          label: words(context, 'Programme', 'Curriculum'),
          figure: progress?.percent == null || progress!.chapters == 0
              ? null
              : '${progress.percent} %',
          caption: progress == null || progress.chapters == 0
              ? words(context, 'Chapitres et cahier', 'Chapters and logbook')
              : words(
                  context,
                  '${progress.completed} sur ${progress.chapters} chapitres',
                  '${progress.completed} of ${progress.chapters} chapters',
                ),
          onTap: () => _open('/progress'),
        ),
      ],
      if (option.isHomeroom)
        MobileTile(
          key: const ValueKey('class-reports'),
          icon: Icons.workspace_premium_outlined,
          label: words(context, 'Bulletins', 'Report cards'),
          attention: comments > 0,
          figure: comments > 0 ? '$comments' : null,
          caption: comments > 0
              ? words(
                  context,
                  comments == 1
                      ? 'appréciation à écrire'
                      : 'appréciations à écrire',
                  comments == 1 ? 'comment to write' : 'comments to write',
                )
              : words(context, 'Appréciations', 'Comments'),
          onTap: () => _open('/report-cards'),
        ),
      if (register != null)
        MobileTile(
          key: const ValueKey('class-register'),
          icon: Icons.fact_check_outlined,
          label: words(context, 'Appel du jour', 'Daily register'),
          attention: !register.done,
          caption: register.done
              ? words(context, 'Terminé', 'Finished')
              : words(context, 'À faire', 'To do'),
          onTap: () => _open('$_path/attendance'),
        ),
    ];
  }
}

bool _concerns(TeacherSession session, TeacherAssignmentOption option) =>
    session.classGroupId == option.classGroupId &&
    (option.classSubjectId == null ||
        session.classSubjectId == option.classSubjectId);

class _Pupils extends StatefulWidget {
  const _Pupils({required this.roster, required this.path});

  final LiveRosterController roster;
  final String path;

  @override
  State<_Pupils> createState() => _PupilsState();
}

class _PupilsState extends State<_Pupils> {
  /// A class one can take in at a glance needs no search.
  static const _searchable = 8;
  String _search = '';

  @override
  Widget build(BuildContext context) => LWatch(() {
    final roster = widget.roster;
    final pupils = roster.students.value;
    final error = roster.errorMessage.value;
    final found = pupils
        .where((p) => searchText(p.fullName).contains(_search))
        .toList();
    return MobileSection(
      title: pupils.isEmpty
          ? context.tr.students
          : '${context.tr.students} · ${pupils.length}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error.isNotEmpty)
            MobileNote(
              icon: Icons.cloud_off_outlined,
              text: words(
                context,
                'La liste des élèves est indisponible.',
                'The student list is unavailable.',
              ),
              action: context.tr.retry,
              onAction: roster.load,
            )
          else if (roster.loading.value && pupils.isEmpty)
            const LinearProgressIndicator()
          else if (pupils.isEmpty)
            MobileNote(
              icon: Icons.groups_outlined,
              text: context.tr.noStudentsFound,
            ),
          if (pupils.length > _searchable) ...[
            TextField(
              key: const ValueKey('pupil-search'),
              decoration: InputDecoration(
                hintText: context.tr.searchForAStudent,
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _search = searchText(value)),
            ),
            const SizedBox(height: 8),
          ],
          if (found.isNotEmpty)
            MobileRows(
              children: [
                for (final pupil in found)
                  MobileRow(
                    key: ValueKey('pupil-${pupil.id}'),
                    leading: ExcludeSemantics(
                      child: PersonAvatar(
                        initials: pupil.initials,
                        photoUrl: pupil.photoUrl,
                      ),
                    ),
                    title: pupil.fullName,
                    onTap: () => context.push(
                      '${widget.path}/student/${Uri.encodeComponent(pupil.id)}',
                    ),
                  ),
              ],
            )
          else if (pupils.isNotEmpty)
            MobileNote(
              icon: Icons.search_off,
              text: context.tr.noStudentsFound,
            ),
        ],
      ),
    );
  });
}
