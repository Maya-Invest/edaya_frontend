import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/people.dart';
import 'writer.dart';

String attendanceName(String? status, String Function(String en, String fr) t) => switch (status) {
  'present' => t('Present', 'Présent'),
  'late' => t('Late', 'En retard'),
  'absent' => t('Absent', 'Absent'),
  'excused' => t('Excused', 'Justifiée'),
  'rejected' => t('Not accepted', 'Refusée'),
  'pending' => t('To review', 'À examiner'),
  _ => t('Not marked', 'Non pointé'),
};

/// Whether anyone gave or judged a reason for an absence.
bool _reviewed(String? justification) => justification != null && justification != 'none';

Tone attendanceTone(String? status) => switch (status) {
  'present' || 'excused' => Tone.ok,
  'late' || 'pending' => Tone.warn,
  'absent' || 'rejected' => Tone.danger,
  _ => Tone.neutral,
};

/// The roll call of one day or one lesson.
///
/// Each student is one row. With the keyboard, P, L or A marks the student
/// and moves to the next one.
class Register extends StatefulWidget {
  const Register({
    super.key,
    required this.bench,
    required this.occurrence,
    required this.writer,
    this.writable = true,
  });
  final Bench bench;
  final Occurrence occurrence;
  final AttendanceWriter writer;
  final bool writable;

  @override
  State<Register> createState() => _RegisterState();
}

class _RegisterState extends State<Register> with LevitStateMixin {
  late final _changes = own(LxVar<Map<String, String>>(const {}, isSensitive: true));
  late final _busy = own(false.lx);
  late final _error = own(LxVar<String?>(null));
  late Drafts _drafts;
  final _focus = <String, FocusNode>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drafts = context.drafts;
  }

  @override
  void dispose() {
    for (final node in _focus.values) {
      node.dispose();
    }
    _drafts.mark(this, false);
    super.dispose();
  }

  void _set(Map<String, String> changes) {
    _changes.value = changes;
    _drafts.mark(this, changes.isNotEmpty);
  }

  void _mark(AttendanceCall call, String id, String status) {
    final next = {..._changes.value};
    call.statuses[id] == status ? next.remove(id) : next[id] = status;
    _set(next);
  }

  Future<void> _save(AttendanceCall call) async {
    _busy.value = true;
    _error.value = null;
    final t = context.lang.t;
    final messenger = ScaffoldMessenger.of(context);
    final session = context.session;
    final work = context.work;
    final complete = {...call.statuses, ..._changes.value}.length == call.students.length;
    try {
      await widget.writer.save(
        widget.occurrence,
        _changes.value,
        () => mounted && identical(session.work, work),
        expectedRoster: call.ids,
      );
      if (!mounted) return;
      _set(const {});
      session.touch(const ['attendance']);
      showToast(
        messenger,
        call.submitted
            ? t('Correction saved.', 'Correction enregistrée.')
            : complete
            ? t('Attendance submitted.', 'Appel transmis.')
            : t('Draft saved. Finish it later.', 'Brouillon enregistré. À terminer plus tard.'),
      );
    } catch (error) {
      if (!mounted) return;
      _error.value = error is ApiError && error.status == 409
          ? t(
              'Someone changed this roll call or the class list. Refresh, then mark again.',
              'Cet appel ou la liste de classe a changé. Actualisez, puis pointez à nouveau.',
            )
          : describeError(error, t);
    } finally {
      if (mounted) _busy.value = false;
    }
  }

  @override
  Widget build(BuildContext context) => Reads<AttendanceCall>(
    key: ValueKey(widget.occurrence.key),
    topics: const ['attendance'],
    load: () => widget.writer.read(widget.occurrence),
    builder: (context, call) => LWatch(() => _sheet(context, call)),
  );

  String _s(int n) => n < 2 ? '' : 's';

  Widget _sheet(BuildContext context, AttendanceCall call) {
    final t = context.t;
    final group = widget.occurrence.group;
    final marked = {...call.statuses, ..._changes()};
    final busy = _busy();
    final validate = widget.writer.allowed('ATTENDANCE_VALIDATE', group);
    final record =
        widget.writable &&
        widget.writer.allowed('ATTENDANCE_RECORD', group) &&
        (!call.submitted || validate);
    final missing = call.students.length - marked.length;
    if (call.students.isEmpty) {
      return Notice(
        t(
          'No student was in this class on that day.',
          'Aucun élève n’était dans cette classe ce jour-là.',
        ),
      );
    }
    int count(String status) => marked.values.where((v) => v == status).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (call.submitted)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: Notice(
              record
                  ? t(
                      'Submitted. Anything you change is kept as a correction with your name.',
                      'Appel transmis. Chaque modification est conservée comme correction à votre nom.',
                    )
                  : t('Submitted.', 'Appel transmis.'),
              tone: Tone.ok,
            ),
          )
        else if (call.draft.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: Notice(t('A draft, not submitted yet.', 'Brouillon, pas encore transmis.')),
          ),
        SectionCard(
          null,
          children: [
            Wrap(
              spacing: Gap.md,
              runSpacing: Gap.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    [
                      t(
                        '${count('present')} present',
                        '${count('present')} présent${_s(count('present'))}',
                      ),
                      t('${count('late')} late', '${count('late')} en retard'),
                      t(
                        '${count('absent')} absent',
                        '${count('absent')} absent${_s(count('absent'))}',
                      ),
                      if (missing > 0) t('$missing to mark', '$missing à pointer'),
                    ].join(' · '),
                    style: context.type.titleSmall,
                  ),
                ),
                if (record && missing > 0)
                  OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => _set({
                            ..._changes.value,
                            for (final id in call.ids)
                              if (!marked.containsKey(id)) id: 'present',
                          }),
                    icon: const Icon(Icons.done_all, size: 18),
                    label: Text(t('Everyone else is present', 'Tous les autres sont présents')),
                  ),
              ],
            ),
            const SizedBox(height: Gap.sm),
            Ruled(gap: 0, [
              for (final (i, student) in call.students.indexed)
                _row(
                  context,
                  call,
                  student,
                  i + 1 < call.students.length ? call.students[i + 1].id : null,
                  marked[student.id],
                  record && !busy,
                  validate,
                ),
            ]),
            if (_error() case final error?) ...[
              const SizedBox(height: Gap.md),
              Notice(error, tone: Tone.danger, live: true),
            ],
            if (record) ...[
              const SizedBox(height: Gap.lg),
              Wrap(
                spacing: Gap.sm,
                children: [
                  BusyButton(
                    label: call.submitted
                        ? t('Save corrections', 'Enregistrer les corrections')
                        : missing == 0
                        ? t('Submit attendance', 'Transmettre l’appel')
                        : t('Save as a draft', 'Enregistrer en brouillon'),
                    busy: busy,
                    onPressed: _changes().isEmpty ? null : () => _save(call),
                  ),
                  if (_changes().isNotEmpty)
                    TextButton(
                      onPressed: busy ? null : () => _set(const {}),
                      child: Text(t('Undo my marks', 'Annuler mes pointages')),
                    ),
                ],
              ),
              if (!call.submitted && missing > 0)
                Padding(
                  padding: const EdgeInsets.only(top: Gap.sm),
                  child: Text(
                    t(
                      'Attendance is submitted once every student is marked.',
                      'L’appel est transmis une fois tous les élèves pointés.',
                    ),
                    style: context.type.bodySmall,
                  ),
                ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    AttendanceCall call,
    Json student,
    String? next,
    String? status,
    bool enabled,
    bool validate,
  ) {
    final t = context.t;
    final name = personName(student);
    final official = call.official[student.id];
    final node = _focus.putIfAbsent(student.id, () => FocusNode(debugLabel: 'register'));
    void mark(String value) {
      _mark(call, student.id, value);
      if (next != null) _focus[next]?.requestFocus();
    }

    final justified = official?.opt('justificationStatus');
    return Focus(
      focusNode: node,
      onKeyEvent: !enabled
          ? null
          : (_, event) {
              if (event is! KeyDownEvent) return KeyEventResult.ignored;
              final value = switch (event.logicalKey) {
                LogicalKeyboardKey.keyP => 'present',
                LogicalKeyboardKey.keyL || LogicalKeyboardKey.keyR => 'late',
                LogicalKeyboardKey.keyA => 'absent',
                _ => null,
              };
              if (value == null) return KeyEventResult.ignored;
              mark(value);
              return KeyEventResult.handled;
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: LayoutBuilder(
          builder: (context, box) {
            final who = Row(
              children: [
                Portrait(student, size: 30, student: true),
                const SizedBox(width: Gap.sm),
                Expanded(child: Text(name, style: context.type.labelMedium)),
              ],
            );
            final choice = Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (official != null && official['status'] != 'present' && _reviewed(justified))
                  StatusPill(attendanceName(justified, t), tone: attendanceTone(justified)),
                if (official != null && official['status'] != 'present')
                  TextButton(
                    onPressed: () => widget.bench.act('justify', on: official.id),
                    child: Text(
                      validate && !const {'excused', 'rejected'}.contains(justified)
                          ? t('Reason', 'Justifier')
                          : t('See reason', 'Voir le motif'),
                    ),
                  ),
                if (enabled)
                  Semantics(
                    label: name,
                    container: true,
                    child: Segmented<String?>(
                      value: status,
                      label: name,
                      options: {
                        'present': t('Present', 'Présent'),
                        'late': t('Late', 'Retard'),
                        'absent': t('Absent', 'Absent'),
                      },
                      onChanged: (value) => _mark(call, student.id, value!),
                    ),
                  )
                else
                  StatusPill(attendanceName(status, t), tone: attendanceTone(status)),
              ],
            );
            return box.maxWidth < 520
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [who, const SizedBox(height: 6), choice],
                  )
                : Row(
                    children: [
                      Expanded(child: who),
                      choice,
                    ],
                  );
          },
        ),
      ),
    );
  }
}

/// Decides whether the reason given for an absence is accepted.
class JustificationForm extends StatelessWidget {
  const JustificationForm(
    this.bench,
    this.occurrence,
    this.writer, {
    super.key,
    this.record,
    this.subtitle,
    this.onClose,
    this.onDone,
  });
  final Bench bench;
  final Occurrence occurrence;
  final AttendanceWriter writer;

  /// The mark to review. Without one it is the subject of the open action.
  final String? record;
  final Widget? subtitle;
  final VoidCallback? onClose, onDone;

  @override
  Widget build(BuildContext context) => FormRead<Json>(
    bench,
    load: () async {
      final row = await context.work.client.attendance.get(record ?? bench.subject!);
      if (row['sheetId'] != null && row['sheetId'] != occurrence.key) throw ApiError(403, null);
      return row;
    },
    builder: (context, row) {
      final t = context.t;
      final lang = context.lang;
      final work = context.work;
      final decided = const {'excused', 'rejected'}.contains(row['justificationStatus']);
      final may =
          !decided &&
          row['status'] != 'present' &&
          writer.allowed('ATTENDANCE_VALIDATE', occurrence.group);
      if (!may) {
        return Inspector(
          cards: true,
          title: t('Reason for the absence', 'Motif de l’absence'),
          subtitle: subtitle,
          onClose: onClose ?? bench.endAction,
          child: SectionCard(
            t('Details', 'Détails'),
            children: [
              Facts([
                (t('Mark', 'Pointage'), attendanceName(row.opt('status'), t)),
                (
                  t('Reason', 'Motif'),
                  !_reviewed(row.opt('justificationStatus'))
                      ? t('Not reviewed', 'Non examiné')
                      : attendanceName(row.opt('justificationStatus'), t),
                ),
                (t('Explanation', 'Explication'), row.opt('reason') ?? '—'),
                if (row.opt('notes') != null) (t('Notes', 'Remarques'), row.s('notes')),
                if (row.opt('justifiedAt') != null)
                  (
                    t('Reviewed', 'Examiné'),
                    lang.dateTime(schoolTime(work, row.opt('justifiedAt'))),
                  ),
                if (row.opt('correctedAt') != null)
                  (
                    t('Corrected', 'Corrigé'),
                    lang.dateTime(schoolTime(work, row.opt('correctedAt'))),
                  ),
              ]),
            ],
          ),
        );
      }
      return FormPanel(
        title: t('Reason for the absence', 'Motif de l’absence'),
        subtitle: subtitle,
        onClose: onClose ?? bench.endAction,
        onDone: onDone,
        submit: t('Save decision', 'Enregistrer la décision'),
        done: t('Decision saved.', 'Décision enregistrée.'),
        items: [
          ChoiceItem(
            'decision',
            t('Decision', 'Décision'),
            initial: 'excused',
            options: {
              'excused': t('Accept the reason', 'Accepter le motif'),
              'rejected': t('Do not accept it', 'Refuser le motif'),
            },
          ),
          TextItem(
            'reason',
            t('Reason given', 'Motif invoqué'),
            initial: row.s('reason'),
            lines: 2,
          ),
          TextItem(
            'notes',
            t('Notes for staff', 'Remarques internes'),
            initial: row.s('notes'),
            required: false,
            lines: 2,
          ),
        ],
        onSubmit: (values) => context.session.run(
          'review-attendance-justification',
          {
            ...occurrence.anchor,
            'studentId': row['studentId'],
            'decision': values['decision'],
            'reason': values.s('reason'),
            'notes': values.opt('notes'),
          },
          touches: const ['attendance'],
        ),
      );
    },
  );
}
