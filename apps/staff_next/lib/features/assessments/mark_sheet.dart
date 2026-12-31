import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/class_context.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../timetable/lesson_forms.dart' show decimalOf;
import 'assessment.dart';
import 'assessment_form.dart';
import 'assessments.dart';
import 'marks_review.dart';

/// One assessment: its marks first, then what it was and what changed.
class MarkSheet extends StatelessWidget {
  const MarkSheet({super.key, required this.bench, required this.book, required this.item});
  final Bench bench;
  final AssessmentBook book;
  final Assessment item;

  Future<MarksReview> _load(Workspace work) async {
    final review = MarksReview(
      await work.client.getAssessmentMarksReview({'assessmentId': item.id}),
    );
    if (review.id != item.id || review.assessment['classGroupId'] != book.group.id) {
      throw ApiError(404, null);
    }
    return review;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final offering = item.row.s('classSubjectId');
    final manages = book.manages(offering);
    final marks = ['GRADE_READ', 'GRADE_MANAGE'].any((p) => book.allows(p, offering));
    final tabs = {
      if (marks) '': item.homework ? t('Handed in', 'Travaux rendus') : t('Marks', 'Notes'),
      'details': t('Details', 'Détails'),
      if (marks) 'history': t('History', 'Historique'),
    };
    final asked = bench.tab == 'grading' ? '' : bench.tab;
    final tab = tabs.containsKey(asked) ? asked : tabs.keys.first;
    final next = bench.neighbour(1), previous = bench.neighbour(-1);
    if (const {'approve', 'reject', 'withdraw'}.contains(bench.action) && marks) {
      return FormRead<MarksReview>(
        bench,
        load: () => _load(context.work),
        builder: (context, review) => _Decision(bench, book, review),
      );
    }
    return Inspector(
      cards: true,
      title: item.row.s('title'),
      subtitle: Text(
        [
          catalogLabel(item.subject, lang.code),
          kindName(item.kind, t),
          lang.date(item.date, utc: true),
        ].join(' · '),
      ),
      status: [if (item.row['completedAt'] != null) StatusPill(t('Held', 'Passée'), tone: Tone.ok)],
      onClose: bench.close,
      trailing: [
        IconButton(
          tooltip: t('Previous assessment', 'Évaluation précédente'),
          onPressed: previous == null ? null : () => bench.open(previous),
          icon: const Icon(Icons.keyboard_arrow_up),
        ),
        IconButton(
          tooltip: t('Next assessment', 'Évaluation suivante'),
          onPressed: next == null ? null : () => bench.open(next),
          icon: const Icon(Icons.keyboard_arrow_down),
        ),
      ],
      actions: [
        if (manages) ...[
          OutlinedButton(onPressed: () => bench.act('edit'), child: Text(t('Edit', 'Modifier'))),
          if (item.row['completedAt'] == null && item.row['marksStatus'] != 'submitted')
            AsyncButton(
              label: t('Mark as held', 'Marquer comme passée'),
              onPressed: () => _complete(context),
            ),
          // Submitted marks keep their assessment.
          if (item.row['marksStatus'] != 'submitted')
            TextButton(onPressed: () => _remove(context), child: Text(t('Delete', 'Supprimer'))),
        ],
      ],
      tabs: TabStrip(value: tab, tabs: tabs, onChanged: bench.show),
      child: tab == 'details'
          ? _Details(item)
          : Reads<MarksReview>(
              key: ValueKey(item.id),
              topics: const ['grades'],
              load: () => _load(context.work),
              builder: (context, review) => tab == 'history'
                  ? _History(bench, book, review)
                  : _Sheet(
                      key: ValueKey((item.id, bench.action == 'correct')),
                      bench: bench,
                      book: book,
                      item: item,
                      review: review,
                      correcting: bench.action == 'correct',
                    ),
            ),
    );
  }

  Future<void> _complete(BuildContext context) async {
    final session = context.session;
    await runNow(context, () async {
      await unchanged(context, book, item);
      await session.run(
        'complete-assessment',
        {'assessmentId': item.id},
        touches: const ['assessments'],
      );
    }, done: context.t('Marked as held.', 'Marquée comme passée.'));
  }

  Future<void> _remove(BuildContext context) async {
    final t = context.t;
    final session = context.session;
    final count = item.count ?? 0;
    final sure = await confirm(
      context,
      title: t('Delete “${item.row.s('title')}”?', 'Supprimer « ${item.row.s('title')} » ?'),
      detail: count == 0
          ? t('No marks have been entered.', 'Aucune note n’a été saisie.')
          : t(
              'The $count marks already entered are deleted with it. This cannot be undone.',
              'Les $count notes déjà saisies seront supprimées avec elle. C’est irréversible.',
            ),
      action: t('Delete', 'Supprimer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final done = await runNow(context, () async {
      await unchanged(context, book, item);
      await session.run(
        'remove-assessment',
        {'assessmentId': item.id},
        touches: const ['assessments', 'timetable', 'grades'],
      );
    }, done: t('Assessment deleted.', 'Évaluation supprimée.'));
    if (done) bench.close();
  }
}

class _Details extends StatelessWidget {
  const _Details(this.item);
  final Assessment item;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final row = item.row;
    final summary = AssessmentsPage.rowOf(item);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (row.opt('description') case final text?)
          SectionCard(t('Instructions', 'Consignes'), children: [SelectableText(text)]),
        SectionCard(
          t('Details', 'Détails'),
          children: [
            Facts([
              if (item.homework) ...[
                if (row.opt('createdAt') != null)
                  (t('Given', 'Donné le'), lang.date(schoolTime(work, row.opt('createdAt')))),
                (t('Due', 'À rendre le'), lang.date(item.date, utc: true)),
              ] else ...[
                if (row.opt('startsAt') != null)
                  (t('Starts', 'Début'), lang.dateTime(schoolTime(work, row.opt('startsAt')))),
                if (row.opt('endsAt') != null)
                  (t('Ends', 'Fin'), lang.dateTime(schoolTime(work, row.opt('endsAt')))),
                (t('Average', 'Moyenne'), averageOf(summary, lang)),
              ],
              (t('Marked out of', 'Notée sur'), lang.number(row['maxScore'] as num)),
              (t('Coefficient', 'Coefficient'), lang.number((row['coefficient'] ?? 1) as num)),
              if (row.opt('completedAt') != null)
                (t('Held', 'Passée le'), lang.dateTime(schoolTime(work, row.opt('completedAt')))),
            ]),
          ],
        ),
        if (item.attachments.isNotEmpty)
          SectionCard(
            t('Files handed out', 'Fichiers distribués'),
            children: [
              Ruled(gap: 6, [
                for (final file in item.attachments)
                  Text('${file.s('name')} · ${file.s('size')}', style: context.type.bodyMedium),
              ]),
            ],
          ),
      ],
    );
  }
}

typedef _Entry = ({String score, String designation, String notes, String? status});

/// The marks of the whole class, typed one under the other.
///
/// Enter or the arrows go to the next student. The class is saved in one go,
/// so either every mark is kept or none is.
class _Sheet extends StatefulWidget {
  const _Sheet({
    super.key,
    required this.bench,
    required this.book,
    required this.item,
    required this.review,
    required this.correcting,
  });
  final Bench bench;
  final AssessmentBook book;
  final Assessment item;
  final MarksReview review;

  /// Asks for changes to marks that were already submitted.
  final bool correcting;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> with LevitStateMixin {
  late final _drafts = own(LxVar<Map<String, _Entry>>(const {}, isSensitive: true));
  late final _busy = own(false.lx);
  late final _error = own(LxVar<String?>(null));
  final _started = <String, _Entry>{};
  final _fields = <String, ({TextEditingController score, FocusNode focus})>{};
  final _reason = TextEditingController();
  late Drafts _guard;

  MarksReview get review => widget.review;
  bool get _homework => widget.item.homework;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _guard = context.drafts;
  }

  @override
  void didUpdateWidget(_Sheet old) {
    super.didUpdateWidget(old);
    if (identical(old.review, review)) return;
    for (final student in review.students) {
      if (_drafts.value.containsKey(student.id)) continue;
      _fields[student.id]?.score.text = _shown(_official(student.id));
    }
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.score.dispose();
      field.focus.dispose();
    }
    _reason.dispose();
    _guard.mark(this, false);
    super.dispose();
  }

  String _decimal(String value) => context.lang.code == 'fr' ? value.replaceAll('.', ',') : value;

  String _shown(_Entry entry) => switch (entry.designation) {
    'absent' => 'ABS',
    'exempt' => context.lang.t('EXE', 'DISP'),
    _ => _decimal(entry.score),
  };

  _Entry _official(String id) {
    final row = review.result(id);
    final mark = gradeDraft(row);
    return (
      score: mark.score,
      designation: mark.designation,
      notes: row?.s('notes') ?? '',
      status: row?.opt('status'),
    );
  }

  ({TextEditingController score, FocusNode focus}) _field(String id) => _fields.putIfAbsent(
    id,
    () => (
      score: TextEditingController(text: _shown(_drafts.value[id] ?? _official(id))),
      focus: FocusNode(),
    ),
  );

  bool _editable(String id) => widget.correcting ? review.correctable(id) : review.editable(id);

  void _set(String id, _Entry entry) {
    final official = _official(id);
    _started.putIfAbsent(id, () => official);
    final next = {..._drafts.value};
    entry == official ? next.remove(id) : next[id] = entry;
    if (!next.containsKey(id)) _started.remove(id);
    _drafts.value = next;
    _error.value = null;
    _guard.mark(this, next.isNotEmpty);
  }

  /// "a" writes an absence and "d" or "e" an exemption, so the hands stay on
  /// the number keys.
  void _type(String id, String raw) {
    final entry = _drafts.value[id] ?? _official(id);
    final text = raw.trim().toLowerCase();
    if (text.startsWith('a')) {
      _designate(id, 'absent');
    } else if (text.startsWith('d') || text.startsWith('e')) {
      _designate(id, 'exempt');
    } else {
      _set(id, (
        score: raw.trim(),
        designation: 'scored',
        notes: entry.notes,
        status: entry.status,
      ));
    }
  }

  void _designate(String id, String designation) {
    final entry = _drafts.value[id] ?? _official(id);
    final next = (
      score: designation == 'scored' ? entry.score : '',
      designation: designation,
      notes: entry.notes,
      status: entry.status,
    );
    _set(id, next);
    final field = _field(id);
    field.score.value = TextEditingValue(
      text: _shown(next),
      selection: TextSelection.collapsed(offset: _shown(next).length),
    );
  }

  void _step(List<Json> roster, int from, int by) {
    for (var i = from + by; i >= 0 && i < roster.length; i += by) {
      if (!_editable(roster[i].id)) continue;
      final field = _field(roster[i].id);
      field.focus.requestFocus();
      field.score.selection = TextSelection(baseOffset: 0, extentOffset: field.score.text.length);
      return;
    }
  }

  bool _blank(_Entry entry) => entry.designation == 'scored' && entry.score.trim().isEmpty;

  Json? _values(_Entry entry) {
    if (_blank(entry)) return _homework && entry.status != null ? const {} : null;
    return review.values((score: entry.score, designation: entry.designation));
  }

  bool _valid(String id, _Entry entry) => _values(entry) != null;

  Future<void> _save() async {
    final t = context.lang.t;
    final session = context.session;
    final messenger = ScaffoldMessenger.of(context);
    final drafts = _drafts.value;
    if (drafts.entries.any((e) => !_valid(e.key, e.value))) {
      _error.value = t(
        'Some marks are not valid. They are outlined in the list.',
        'Certaines notes ne sont pas valides. Elles sont signalées dans la liste.',
      );
      return;
    }
    if (widget.correcting && _reason.text.trim().isEmpty) {
      _error.value = t('Explain why the marks change.', 'Expliquez pourquoi les notes changent.');
      return;
    }
    _busy.value = true;
    _error.value = null;
    try {
      if (widget.correcting) {
        await session.run('request-assessment-marks-correction', {
          ...review.revisions,
          'reason': _reason.text.trim(),
          'changes': [
            for (final e in drafts.entries)
              {
                'resultId': review.result(e.key)!.id,
                'proposed': {
                  ..._values(e.value)!,
                  'notes': e.value.notes.trim().isEmpty ? null : e.value.notes.trim(),
                  'status': ?e.value.status,
                },
              },
          ],
        });
      } else {
        await session.runAll('record-assessment-results', {
          ...review.revisions,
          'results': [
            for (final e in drafts.entries)
              {
                'id': review.result(e.key)?.id ?? 'ar-${review.id}-${e.key}',
                'studentId': e.key,
                ..._values(e.value)!,
                if (e.value.notes.trim().isNotEmpty) 'notes': e.value.notes.trim(),
                'status': ?e.value.status,
              },
          ],
        });
      }
      if (!mounted) return;
      _started.clear();
      _drafts.value = const {};
      _guard.mark(this, false);
      showToast(
        messenger,
        widget.correcting
            ? t('Correction sent for review.', 'Correction envoyée pour validation.')
            : drafts.length == 1
            ? t('1 mark saved.', '1 note enregistrée.')
            : t('${drafts.length} marks saved.', '${drafts.length} notes enregistrées.'),
      );
      if (widget.correcting) widget.bench.endAction();
      session.touch(const ['grades', 'assessments', 'corrections']);
    } catch (error) {
      if (!mounted) return;
      if (error is ApiError && error.status == 409) {
        session.touch(const ['grades']);
        _error.value = t(
          'Someone else changed these marks. The current ones are now shown next to yours. Check them, then save again.',
          'Quelqu’un a modifié ces notes. Les notes actuelles apparaissent à côté des vôtres. Vérifiez-les, puis enregistrez à nouveau.',
        );
      } else {
        _error.value = describeError(error, t);
      }
    } finally {
      if (mounted) _busy.value = false;
    }
  }

  Future<void> _submit() async {
    final t = context.t;
    final session = context.session;
    final sure = await confirm(
      context,
      title: t('Submit these marks?', 'Transmettre ces notes ?'),
      detail: t(
        'They are then locked. Later changes go through a correction that someone approves.',
        'Elles seront verrouillées. Les changements suivants passeront par une correction à valider.',
      ),
      action: t('Submit', 'Transmettre'),
    );
    if (!sure || !mounted) return;
    await runNow(
      context,
      () => session.run(
        'submit-assessment-marks',
        review.revisions,
        touches: const ['grades', 'assessments', 'corrections'],
      ),
      done: t('Marks submitted.', 'Notes transmises.'),
    );
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final offering = widget.item.row.s('classSubjectId');
    final enters = !widget.book.locked && widget.book.allows('GRADE_MANAGE', offering);
    final drafts = _drafts();
    final busy = _busy();
    final roster = review.students;
    final open = enters && roster.any((s) => _editable(s.id));
    if (roster.isEmpty) {
      return Notice(
        t(
          'No student was taking this subject on that day.',
          'Aucun élève ne suivait cette matière ce jour-là.',
        ),
      );
    }
    final missing = roster.where((s) {
      final entry = drafts[s.id] ?? _official(s.id);
      return _homework ? entry.status == null && _blank(entry) : _blank(entry);
    }).length;
    final pending = review.corrections.where((c) => c['status'] == 'pending').firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!review.completed && !_homework)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: Notice(
              t(
                'The grading scale is being applied. Marks open again when it is done.',
                'Le barème est en cours d’application. La saisie rouvrira ensuite.',
              ),
              tone: Tone.warn,
            ),
          )
        else if (widget.correcting)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: Notice(
              t(
                'Change only the marks that are wrong. They apply once someone approves them.',
                'Modifiez seulement les notes erronées. Elles s’appliquent après approbation.',
              ),
            ),
          )
        else if (review.status == 'submitted')
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: Notice(
              pending == null
                  ? t('Submitted and locked.', 'Transmises et verrouillées.')
                  : t(
                      'A correction is waiting for a decision.',
                      'Une correction attend une décision.',
                    ),
              tone: pending == null ? Tone.ok : Tone.warn,
              action: pending != null
                  ? TextButton(
                      onPressed: () => widget.bench.show('history'),
                      child: Text(t('See it', 'La voir')),
                    )
                  : enters && review.allowed('requestCorrection')
                  ? TextButton(
                      onPressed: () => widget.bench.act('correct'),
                      child: Text(t('Ask for a correction', 'Demander une correction')),
                    )
                  : null,
            ),
          ),
        SectionCard(
          null,
          children: [
            Wrap(
              spacing: Gap.md,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  missing == 0
                      ? t(
                          'All ${roster.length} students done',
                          'Les ${roster.length} élèves sont renseignés',
                        )
                      : t(
                          '$missing of ${roster.length} left',
                          '$missing sur ${roster.length} à renseigner',
                        ),
                  style: context.type.titleSmall,
                ),
                if (open)
                  Text(
                    t(
                      'Enter for the next student · A absent · E exempt',
                      'Entrée : élève suivant · A absent · D dispensé',
                    ),
                    style: context.type.labelSmall,
                  ),
              ],
            ),
            const SizedBox(height: Gap.sm),
            Ruled(gap: 0, [
              for (final (i, student) in roster.indexed) _row(roster, i, student, enters, busy),
            ]),
            if (widget.correcting) ...[
              const SizedBox(height: Gap.md),
              TextField(
                controller: _reason,
                enabled: !busy,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: t('Why do these marks change?', 'Pourquoi ces notes changent-elles ?'),
                ),
              ),
            ],
            if (_error() case final error?) ...[
              const SizedBox(height: Gap.md),
              Notice(error, tone: Tone.danger, live: true),
            ],
            if (open) ...[
              const SizedBox(height: Gap.lg),
              Wrap(
                spacing: Gap.sm,
                runSpacing: Gap.sm,
                children: [
                  BusyButton(
                    label: widget.correcting
                        ? t('Send for approval', 'Envoyer pour validation')
                        : drafts.isEmpty
                        ? t('Everything is saved', 'Tout est enregistré')
                        : t('Save ${drafts.length} marks', 'Enregistrer ${drafts.length} notes'),
                    busy: busy,
                    onPressed: drafts.isEmpty ? null : _save,
                  ),
                  if (!widget.correcting && !_homework && review.draft)
                    AsyncButton(
                      label: t('Submit the marks', 'Transmettre les notes'),
                      icon: Icons.lock_outline,
                      onPressed: drafts.isEmpty && review.allowed('submit') && !busy
                          ? _submit
                          : null,
                    ),
                  if (widget.correcting)
                    TextButton(
                      onPressed: busy ? null : widget.bench.endAction,
                      child: Text(t('Cancel', 'Annuler')),
                    ),
                ],
              ),
              if (!widget.correcting && !_homework && missing > 0)
                Padding(
                  padding: const EdgeInsets.only(top: Gap.sm),
                  child: Text(
                    t(
                      'Marks can be submitted once every student has one, or is absent or exempt.',
                      'Les notes se transmettent une fois chaque élève noté, absent ou dispensé.',
                    ),
                    style: context.type.bodySmall,
                  ),
                ),
            ],
          ],
        ),
      ],
    );
  });

  Widget _row(List<Json> roster, int i, Json student, bool enters, bool busy) {
    final t = context.t;
    final lang = context.lang;
    final id = student.id;
    final name = personName(student);
    final draft = _drafts.value[id];
    final official = _official(id);
    final entry = draft ?? official;
    final editable = enters && _editable(id) && !busy;
    final result = review.result(id);
    final published = result != null && review.published.contains(result.id);
    final maximum = lang.number(review.assessment['maxScore'] as num);
    final converted = review.conversion(result);
    final moved = draft != null && _started[id] != null && _started[id] != official;
    final bad = draft != null && !_valid(id, entry);
    final field = editable ? _field(id) : null;

    final side = Wrap(
      spacing: Gap.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (moved || widget.correcting && draft != null)
          Text(
            t('now ${_mark(official)}', 'actuellement ${_mark(official)}'),
            style: context.type.labelSmall!.copyWith(
              color: moved ? context.ed.warn : context.ed.muted,
            ),
          ),
        if (converted != null && draft == null)
          Text(
            '= ${lang.number(converted['value'] as num)} / ${lang.number(converted['maximum'] as num)}',
            style: context.type.labelSmall,
          ),
        if (published)
          Tooltip(
            message: t('On a published report card', 'Sur un bulletin publié'),
            child: Icon(Icons.lock_outline, size: 16, color: context.ed.muted),
          ),
        if (_homework)
          editable
              ? Segmented<String?>(
                  value: entry.status,
                  label: name,
                  options: {
                    'met': t('Handed in', 'Rendu'),
                    'late': t('Late', 'En retard'),
                    'missed': t('Missing', 'Non rendu'),
                    'excused': t('Excused', 'Dispensé'),
                  },
                  onChanged: (value) => _set(id, (
                    score: entry.score,
                    designation: entry.designation,
                    notes: entry.notes,
                    status: value,
                  )),
                )
              : StatusPill(switch (result == null ? 'missing' : submission(result)) {
                  'submitted' => t('Handed in', 'Rendu'),
                  'late' => t('Late', 'En retard'),
                  _ => t('Missing', 'Non rendu'),
                }),
        if (field == null)
          SizedBox(
            width: 110,
            child: Text(
              _blank(entry) ? '—' : _mark(entry),
              textAlign: TextAlign.end,
              style: context.type.labelLarge,
            ),
          )
        else
          SizedBox(
            width: 116,
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: (_, event) {
                if (event is KeyUpEvent) return KeyEventResult.ignored;
                final by = switch (event.logicalKey) {
                  LogicalKeyboardKey.arrowDown => 1,
                  LogicalKeyboardKey.arrowUp => -1,
                  _ => 0,
                };
                if (by == 0) return KeyEventResult.ignored;
                _step(roster, i, by);
                return KeyEventResult.handled;
              },
              child: Semantics(
                label: t('Mark of $name out of $maximum', 'Note de $name sur $maximum'),
                child: TextField(
                  controller: field.score,
                  focusNode: field.focus,
                  textAlign: TextAlign.end,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  onChanged: (value) => _type(id, value),
                  onSubmitted: (_) => _step(roster, i, 1),
                  decoration: InputDecoration(
                    isDense: true,
                    suffixText: entry.designation == 'scored' ? '/ $maximum' : null,
                    errorText: bad ? t('Not valid', 'Non valide') : null,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    return Container(
      color: draft == null ? null : context.ed.wash,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(width: 28, child: Text('${i + 1}', style: context.type.labelSmall)),
              Expanded(
                child: Text(name, style: context.type.labelMedium, overflow: TextOverflow.ellipsis),
              ),
              Flexible(
                flex: 2,
                child: Align(alignment: Alignment.centerRight, child: side),
              ),
            ],
          ),
          if (editable && (widget.correcting ? draft != null : entry.notes.isNotEmpty))
            Padding(
              padding: const EdgeInsets.only(left: 28, top: 6),
              child: TextFormField(
                key: ValueKey(('note', id)),
                initialValue: entry.notes,
                onChanged: (value) {
                  final now = _drafts.value[id] ?? _official(id);
                  _set(id, (
                    score: now.score,
                    designation: now.designation,
                    notes: value,
                    status: now.status,
                  ));
                },
                decoration: InputDecoration(
                  isDense: true,
                  labelText: t('Comment for $name', 'Commentaire pour $name'),
                ),
              ),
            )
          else if (entry.notes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 28, top: 2),
              child: Text(entry.notes, style: context.type.bodySmall),
            ),
        ],
      ),
    );
  }

  String _mark(_Entry entry) => markText(context, {
    'designation': entry.designation,
    'score': decimalOf(entry.score),
  }, review.assessment['maxScore'] as num?);
}

/// "12,5 / 20", "Absent" or "—".
String markText(BuildContext context, Json? mark, [num? maximum]) {
  final t = context.t;
  final lang = context.lang;
  if (mark == null) return '—';
  switch (mark['designation']) {
    case 'absent':
      return t('Absent', 'Absent');
    case 'exempt':
      return t('Exempt', 'Dispensé');
  }
  final original = mark.obj('originalEntry');
  final score = original['kind'] == 'numeric' ? original.n('value') : mark.n('score');
  final out = original['kind'] == 'numeric' ? original.n('maximum') : maximum;
  if (score == null) return '—';
  return [lang.number(score), if (out != null) lang.number(out)].join(' / ');
}

class _History extends StatelessWidget {
  const _History(this.bench, this.book, this.review);
  final Bench bench;
  final AssessmentBook book;
  final MarksReview review;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final me = work.account.id;
    final offering = review.assessment.s('classSubjectId');
    final history = review.assessment.obj('marksReview').list('history');
    final decides = book.group.allows('GRADE_VALIDATE');
    final enters = !book.locked && book.allows('GRADE_MANAGE', offering);
    bool may(Json row, String action) =>
        row.obj('allowedActions').on(action) && (action == 'withdraw' ? enters : decides);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          t('Corrections', 'Corrections'),
          children: [
            if (review.corrections.isEmpty)
              Text(t('None asked for.', 'Aucune demande.'), style: context.type.bodySmall),
            Ruled(gap: 0, [
              for (final row in review.corrections)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: Gap.sm,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          correctionPill(context, row.s('status')),
                          Text(
                            [
                              lang.dateTime(schoolTime(work, row.opt('createdAt'))),
                              if (row['authorSubjectId'] == me) t('by you', 'par vous'),
                            ].join(' · '),
                            style: context.type.labelSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(row.s('reason')),
                      MarkChanges(review, row.list('changes')),
                      if (row.opt('rejectionReason') case final reason?)
                        Notice(t('Refused: $reason', 'Refusée : $reason'), tone: Tone.warn),
                      if (row.opt('decidedAt') != null)
                        Text(
                          t(
                            'Decided ${lang.dateTime(schoolTime(work, row.opt('decidedAt')))}',
                            'Décision du ${lang.dateTime(schoolTime(work, row.opt('decidedAt')))}',
                          ),
                          style: context.type.labelSmall,
                        ),
                      if (row.list('revisions').length > 1)
                        for (final version in row.list('revisions'))
                          Text(
                            t(
                              'Version ${version['version']} · ${lang.dateTime(schoolTime(work, version.opt('at')))} · ${version.s('reason')}',
                              'Version ${version['version']} · ${lang.dateTime(schoolTime(work, version.opt('at')))} · ${version.s('reason')}',
                            ),
                            style: context.type.labelSmall,
                          ),
                      Wrap(
                        spacing: Gap.sm,
                        children: [
                          if (may(row, 'approve'))
                            FilledButton.tonal(
                              onPressed: () => bench.act('approve', on: row.id),
                              child: Text(t('Approve', 'Approuver')),
                            ),
                          if (may(row, 'reject'))
                            OutlinedButton(
                              onPressed: () => bench.act('reject', on: row.id),
                              child: Text(t('Refuse', 'Refuser')),
                            ),
                          if (may(row, 'withdraw'))
                            TextButton(
                              onPressed: () => bench.act('withdraw', on: row.id),
                              child: Text(t('Withdraw', 'Retirer la demande')),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
            ]),
          ],
        ),
        SectionCard(
          t('Submissions', 'Transmissions'),
          children: [
            if (history.isEmpty)
              Text(
                t('Not submitted yet.', 'Pas encore transmises.'),
                style: context.type.bodySmall,
              ),
            Ruled(gap: 6, [
              for (final event in history)
                Text(
                  [
                    lang.dateTime(schoolTime(work, event.opt('at'))),
                    if (event['subjectId'] == me) t('by you', 'par vous'),
                    ?event.opt('reason'),
                  ].join(' · '),
                ),
            ]),
          ],
        ),
      ],
    );
  }
}

StatusPill correctionPill(BuildContext context, String status) {
  final t = context.t;
  return switch (status) {
    'pending' => StatusPill(t('To decide', 'À décider'), tone: Tone.warn),
    'approved' => StatusPill(t('Approved', 'Approuvée'), tone: Tone.ok),
    'rejected' => StatusPill(t('Refused', 'Refusée'), tone: Tone.danger),
    'withdrawn' => StatusPill(t('Withdrawn', 'Retirée')),
    _ => StatusPill(status),
  };
}

class MarkChanges extends StatelessWidget {
  const MarkChanges(this.review, this.changes, {super.key});
  final MarksReview review;
  final List<Json> changes;

  @override
  Widget build(BuildContext context) {
    final names = {for (final s in review.students) s.id: personName(s)};
    final maximum = review.assessment['maxScore'] as num?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final change in changes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Wrap(
              spacing: Gap.sm,
              children: [
                Text(
                  names[change['studentId']] ?? context.t('A student', 'Un élève'),
                  style: context.type.labelMedium,
                ),
                Text(
                  '${markText(context, change.obj('before'), maximum)} → ${markText(context, change.obj('proposed'), maximum)}',
                ),
                if (change.obj('proposed').opt('notes') != change.obj('before').opt('notes'))
                  Text(
                    change.obj('proposed').opt('notes') ??
                        context.t('comment removed', 'commentaire retiré'),
                    style: context.type.bodySmall,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Decision extends StatelessWidget {
  const _Decision(this.bench, this.book, this.review);
  final Bench bench;
  final AssessmentBook book;
  final MarksReview review;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final action = bench.action!;
    final row = review.correction(bench.subject);
    if (row == null || !row.obj('allowedActions').on(action)) {
      return Inspector(
        title: t('Correction', 'Correction'),
        onClose: bench.endAction,
        child: Notice(
          t(
            'This correction has already been decided.',
            'Une décision a déjà été prise sur cette correction.',
          ),
          tone: Tone.warn,
        ),
      );
    }
    return FormPanel.on(
      bench,
      title: switch (action) {
        'approve' => t('Approve the correction?', 'Approuver la correction ?'),
        'reject' => t('Refuse the correction?', 'Refuser la correction ?'),
        _ => t('Withdraw the correction?', 'Retirer la demande ?'),
      },
      submit: switch (action) {
        'approve' => t('Approve', 'Approuver'),
        'reject' => t('Refuse', 'Refuser'),
        _ => t('Withdraw', 'Retirer'),
      },
      danger: action != 'approve',
      done: t('Done.', 'C’est fait.'),
      items: [
        NoteItem(row.s('reason')),
        ViewItem((context, _) => MarkChanges(review, row.list('changes'))),
        if (action == 'reject') TextItem.reason(t('Why?', 'Pourquoi ?')),
      ],
      onSubmit: (values) => context.session.run(
        '$action-assessment-marks-correction',
        {
          'correctionId': row.id,
          'expectedVersion': row['version'],
          if (action == 'reject') 'reason': values.s('reason'),
        },
        touches: const ['grades', 'assessments', 'corrections'],
      ),
    );
  }
}
