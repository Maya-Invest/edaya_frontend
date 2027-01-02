import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/places.dart';
import '../../core/class_context.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_period.dart';
import '../../core/scope.dart';
import '../../core/uuid.dart';
import '../classes/class_head.dart';
import '../shared/documents.dart';
import '../shared/list_bench.dart';
import '../shared/peeks.dart' show studentsOf;
import '../shared/terms.dart';
import '../students/student_file.dart';
import '../students/student_report.dart';
import 'report.dart';

/// Every page of the class list, so one screen shows how far the class is.
Future<List<Json>> _roster(Workspace work, String classId, String term, {String? status}) async {
  final found = <Json>[];
  final seen = <String?>{};
  String? cursor;
  do {
    if (!seen.add(cursor)) throw const FormatException('Repeated page');
    final page = await work.client.getClassReportRoster({
      'classGroupId': classId,
      'periodId': term,
      'status': ?status,
      'cursor': ?cursor,
    });
    found.addAll(page.list('items'));
    cursor = page.opt('nextCursor');
  } while (cursor != null);
  final ids = <String>{};
  final rows = [
    for (final row in found)
      if (ids.add(row.s('studentId'))) {...row, 'id': row['studentId']},
  ];
  if (!work.can('STUDENT_READ')) return rows;
  // The same names in the same order as every other list of the class.
  final people = await studentsOf(work, ids.toList());
  return [
    for (final row in rows)
      {...row, if (people[row.id] case final person?) 'studentName': personName(person)},
  ]..sort((a, b) => a.s('studentName').compareTo(b.s('studentName')));
}

String _state(Json row) => row.obj('report').opt('status') ?? 'none';

class ClassReportsPage extends StatelessWidget {
  const ClassReportsPage(this.classId, {super.key});
  final String classId;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    if (schoolPeriods(work).isEmpty) {
      return Workbench(
        title: t('Report cards', 'Bulletins'),
        above: ClassHead(classId, ClassTab.reports),
        body: const NoTerms(),
      );
    }
    final names = {
      'none': t('Not computed', 'À calculer'),
      'draft': t('To publish', 'À publier'),
      'published': t('Published', 'Publiés'),
    };
    return ListBench(
      base: '/classes/${Uri.encodeComponent(classId)}/report-cards',
      title: t('Report cards', 'Bulletins'),
      above: ClassHead(classId, ClassTab.reports),
      byPath: true,
      wide: true,
      topics: const ['reports', 'grades'],
      search: t('Student', 'Élève'),
      load: (query) async {
        final group = await ClassContext.load(work, classId);
        if (!group.allows('REPORT_CARD_READ')) throw ApiError(403, null);
        final rows = await _roster(work, classId, termOf(work, query['periodId'])!.id);
        final asked = query['status'] == 'generated' ? 'draft' : query['status'];
        return ListPage.all(
          rows,
          query,
          extra: (group: group, rows: rows),
          search: (row) => [row['studentName']],
          where: (row) => asked == null || _state(row) == asked,
        );
      },
      labelOf: (row) => row.s('studentName'),
      emptyTitle: t('No student in this class', 'Aucun élève dans cette classe'),
      emptyIcon: Icons.description_outlined,
      intro: (context, bench, page) {
        final data = page?.extra as ({ClassContext group, List<Json> rows})?;
        if (data == null || data.rows.isEmpty) return null;
        return _Advance(bench, data.rows, names);
      },
      actions: (context, bench, page) {
        final data = page?.extra as ({ClassContext group, List<Json> rows})?;
        if (data == null) return const [];
        int count(String state) => data.rows.where((r) => _state(r) == state).length;
        return [
          OutlinedButton.icon(
            onPressed: () => bench.act('documents'),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: Text(t('Documents', 'Documents')),
          ),
          if (data.group.allows('REPORT_CARD_EXPORT') && count('published') > 0)
            OutlinedButton(
              onPressed: () => bench.act('export'),
              child: Text(t('Prepare the PDFs', 'Préparer les PDF')),
            ),
          if (data.group.allows('REPORT_CARD_GENERATE') && count('none') > 0)
            FilledButton(
              onPressed: () => bench.act('compute'),
              child: Text(
                t(
                  'Compute the ${count('none')} missing',
                  'Calculer les ${count('none')} manquants',
                ),
              ),
            )
          else if (data.group.allows('REPORT_CARD_PUBLISH') && count('draft') > 0)
            FilledButton(
              onPressed: () => bench.act('publish'),
              child: Text(t('Publish the class', 'Publier la classe')),
            ),
        ];
      },
      filters: (context, bench) => [
        TermSwitch(bench),
        ChoiceFilter<String>(
          label: t('State', 'État'),
          value: bench.filter('status') == 'generated' ? 'draft' : bench.filterOrNull('status'),
          options: names,
          onChanged: (value) => bench.setFilter({'status': value}),
        ),
      ],
      csvName: 'report-cards',
      csv: [
        (t('Student', 'Élève'), (r) => r['studentName']),
        (t('State', 'État'), (r) => names[_state(r)]),
        (
          t('Average', 'Moyenne'),
          (r) => r['report'] == null ? '' : reportedGrade(r.obj('report'), lang),
        ),
        (t('Rank', 'Rang'), (r) => r['report'] == null ? '' : reportRank(r.obj('report'))),
      ],
      columns: [
        Col(
          label: t('Student', 'Élève'),
          flex: 4,
          cell: (_, r) => TwoLine(
            r.s('studentName'),
            r.obj('report').obj('grading').obj('mention').opt('label'),
          ),
        ),
        Col(
          label: t('Average', 'Moyenne'),
          width: 110,
          end: true,
          cell: (_, r) => Cell(r['report'] == null ? '—' : reportedGrade(r.obj('report'), lang)),
        ),
        Col(
          label: t('Rank', 'Rang'),
          width: 80,
          end: true,
          from: 520,
          cell: (_, r) => Cell(r['report'] == null ? '—' : reportRank(r.obj('report'))),
        ),
        Col(
          label: t('State', 'État'),
          width: 190,
          from: 400,
          cell: (_, r) => r['report'] == null
              ? StatusPill(t('Not computed', 'À calculer'))
              : ReportStatus(r.obj('report')),
        ),
      ],
      panel: (context, bench, id, row) {
        final data = bench.page().lastValue?.extra as ({ClassContext group, List<Json> rows})?;
        if (data == null) return null;
        final term = termOf(work, bench.filterOrNull('periodId'))!;
        if (id == null) {
          return switch (bench.action) {
            'documents' => _ClassDocuments(bench, data.group),
            'compute' ||
            'publish' ||
            'export' => _ClassRun(key: ValueKey((bench.action, term.id)), bench, data.group, term),
            _ => null,
          };
        }
        // Older links name the card instead of the student.
        final found = data.rows.where((r) => r.id == id || r.obj('report').id == id).firstOrNull;
        return found == null
            ? MissingRecord(bench)
            : _Card(key: ValueKey(found.id), bench, data.group, term, found.id);
      },
    );
  }
}

/// How many cards stand at each step. Each figure filters the list.
class _Advance extends StatelessWidget {
  const _Advance(this.bench, this.rows, this.names);
  final Bench bench;
  final List<Json> rows;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final colours = {'published': c.ok, 'draft': c.info, 'none': c.line};
    int count(String state) => rows.where((r) => _state(r) == state).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: Row(
                children: [
                  for (final e in colours.entries)
                    if (count(e.key) case final n when n > 0)
                      Expanded(
                        flex: n,
                        child: ColoredBox(color: e.value),
                      ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: Gap.sm,
          children: [
            for (final e in colours.entries)
              TextButton.icon(
                // A filter, not a group name: dark words, a tint once chosen.
                style: TextButton.styleFrom(
                  foregroundColor: c.ink,
                  backgroundColor: bench.filterOrNull('status') == e.key ? c.tint : null,
                ),
                onPressed: () => bench.setFilter({
                  'status': bench.filterOrNull('status') == e.key ? null : e.key,
                }),
                icon: Icon(Icons.circle, size: 10, color: e.value),
                label: Text('${count(e.key)} · ${names[e.key]!.toLowerCase()}'),
              ),
          ],
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card(this.bench, this.group, this.term, this.studentId, {super.key});
  final Bench bench;
  final ClassContext group;
  final Json term;
  final String studentId;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final next = bench.neighbour(1), previous = bench.neighbour(-1);
    return Reads<StudentFile>(
      load: () => StudentFile.load(
        context.work,
        studentId,
        lang,
        classById: context.book.classById,
        classId: group.id,
        periodId: term.id,
      ),
      topics: const ['students'],
      waiting: Inspector(title: '', onClose: bench.close, child: const LoadingState()),
      failed: (context, error, retry) => ReadFailure(bench, error, retry),
      builder: (context, file) => switch (bench.action) {
        'annual' => AnnualReport(bench, file),
        'comments' => ReportComments(bench, file),
        _ => Inspector(
          cards: true,
          title: file.name,
          subtitle: Text(group.name),
          onClose: bench.close,
          trailing: [
            IconButton(
              tooltip: t('Previous student', 'Élève précédent'),
              onPressed: previous == null ? null : () => bench.open(previous),
              icon: const Icon(Icons.keyboard_arrow_up),
            ),
            IconButton(
              tooltip: t('Next student', 'Élève suivant'),
              onPressed: next == null ? null : () => bench.open(next),
              icon: const Icon(Icons.keyboard_arrow_down),
            ),
            IconButton(
              tooltip: t('Student record', 'Fiche de l’élève'),
              onPressed: () => context.nav.peek('student', studentId),
              icon: const Icon(Icons.person_outline),
            ),
          ],
          child: StudentReport(bench, file),
        ),
      },
    );
  }
}

class _ClassDocuments extends StatelessWidget {
  const _ClassDocuments(this.bench, this.group);
  final Bench bench;
  final ClassContext group;

  @override
  Widget build(BuildContext context) => Inspector(
    cards: true,
    title: context.t('Documents of this class', 'Documents de cette classe'),
    subtitle: Text(group.name),
    onClose: bench.endAction,
    child: SectionCard(
      null,
      children: [
        IssuedDocuments(
          where: {'classGroupId': group.id, 'academicYearId': context.work.yearId},
          name: group.name,
        ),
      ],
    ),
  );
}

/// One card to compute, publish or print.
typedef _Job = ({String studentId, String name, Json body});

/// The same step for the whole class. It counts what will be done first,
/// keeps what worked, and sends only the rest again.
class _ClassRun extends StatefulWidget {
  const _ClassRun(this.bench, this.group, this.term, {super.key});
  final Bench bench;
  final ClassContext group;
  final Json term;

  @override
  State<_ClassRun> createState() => _ClassRunState();
}

class _ClassRunState extends State<_ClassRun> with LevitStateMixin {
  late final String _action;
  late final _left = own(LxVar<List<_Job>?>(null, isSensitive: true));
  late final _skipped = own(0.lx);
  late final _done = own(0.lx);
  late final _busy = own(false.lx);
  late final _error = own(LxVar<String?>(null));
  late Drafts _drafts;

  @override
  void initState() {
    super.initState();
    _action = widget.bench.action!;
  }

  bool _started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drafts = context.drafts;
    if (_started) return;
    _started = true;
    _prepare();
  }

  @override
  void dispose() {
    _drafts.hold(false, owner: this);
    super.dispose();
  }

  Future<void> _prepare() async {
    final work = context.work;
    final t = context.lang.t;
    final term = widget.term.id;
    _error.value = null;
    bool may(String right, String student) =>
        widget.group.allows(right) || work.forStudent(right, student, widget.group.id);
    try {
      final rows = await _roster(work, widget.group.id, term);
      final names = {for (final r in rows) r.id: r.s('studentName')};
      if (_action == 'compute') {
        final jobs = <_Job>[
          for (final row in rows)
            if (row['report'] == null && may('REPORT_CARD_GENERATE', row.id))
              (studentId: row.id, name: names[row.id]!, body: const {}),
        ];
        if (mounted) _left.value = jobs;
        return;
      }
      final cards = [
        for (final card in await work.client.results.listAll({
          'classGroupId': widget.group.id,
          'periodId': term,
          'status': _action == 'publish' ? 'draft' : 'published',
        }))
          if (card['classGroupId'] == widget.group.id &&
              card['periodId'] == term &&
              card['academicYearId'] == work.yearId)
            card,
      ];
      final right = _action == 'publish' ? 'REPORT_CARD_PUBLISH' : 'REPORT_CARD_EXPORT';
      final ready = [
        for (final card in cards)
          if (may(right, card.s('studentId')) &&
              (_action == 'publish'
                  ? card['status'] == 'draft' && publishable(card)
                  : card['status'] == 'published'))
            card,
      ];
      if (!mounted) return;
      _skipped.value = cards.length - ready.length;
      _left.value = [
        for (final card in ready)
          (
            studentId: card.s('studentId'),
            name: names[card['studentId']] ?? '',
            body: _action == 'publish' ? card : {'sourceId': card.id, 'requestId': newUuid()},
          ),
      ];
    } catch (error) {
      if (mounted) _error.value = describeRead(error, t);
    }
  }

  Future<void> _run() async {
    final t = context.lang.t;
    final session = context.session;
    final work = context.work;
    final locale = context.lang.code;
    _busy.value = true;
    _error.value = null;
    _drafts.hold(true, owner: this);
    try {
      if (_action == 'export') {
        final all = _left.value!;
        final kept = <_Job>[];
        for (var i = 0; i < all.length; i += 50) {
          final chunk = all.skip(i).take(50).toList();
          final answer = await session.run('request-document-issuance-batch', {
            'templateKey': 'report-card.v1',
            'academicYearId': work.yearId,
            'locale': locale,
            'items': [
              for (final job in chunk)
                {...job.body, 'studentId': job.studentId, 'classGroupId': widget.group.id},
            ],
          });
          final made = {
            for (final row in answer.list('items'))
              if (row['issuanceId'] != null && row['status'] != 'failed') row['sourceId'],
          };
          if (!mounted) return;
          kept.addAll(chunk.where((job) => !made.contains(job.body['sourceId'])));
          _done.value += made.length;
          _left.value = [...kept, ...all.skip(i + 50)];
        }
        if (kept.isNotEmpty) {
          _error.value = kept.length == 1
              ? t('1 PDF could not be requested.', '1 PDF n’a pas pu être demandé.')
              : t(
                  '${kept.length} PDFs could not be requested.',
                  '${kept.length} PDF n’ont pas pu être demandés.',
                );
        }
      } else {
        while (_left.value!.isNotEmpty) {
          if (!mounted) return;
          final job = _left.value!.first;
          if (_action == 'compute') {
            await computeReport(
              context,
              studentId: job.studentId,
              periodId: widget.term.id,
              quiet: true,
            );
          } else {
            await session.run(
              'publish-report-card-result',
              publishBody(
                job.body,
                session.momentOf('publish-${job.body.id}-${job.body['version']}'),
              ),
            );
          }
          if (!mounted) return;
          _done.value++;
          _left.value = _left.value!.skip(1).toList();
        }
      }
    } catch (error) {
      if (mounted) {
        final name = _action == 'export' ? null : _left.value!.firstOrNull?.name;
        _error.value = [?name, describeError(error, t)].join(t(': ', ' : '));
      }
    } finally {
      _drafts.hold(false, owner: this);
      session.touch(const ['reports', 'documents']);
      if (mounted) _busy.value = false;
    }
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final left = _left();
    final done = _done(), busy = _busy();
    final total = done + (left?.length ?? 0);
    final (title, question, action, finished) = switch (_action) {
      'compute' => (
        t('Compute the missing report cards', 'Calculer les bulletins manquants'),
        total == 1
            ? t(
                '1 report card will be computed from the marks entered so far. Families see nothing yet.',
                '1 bulletin sera calculé à partir des notes saisies. Les familles ne voient rien pour l’instant.',
              )
            : t(
                '$total report cards will be computed from the marks entered so far. Families see nothing yet.',
                '$total bulletins seront calculés à partir des notes saisies. Les familles ne voient rien pour l’instant.',
              ),
        t('Compute', 'Calculer'),
        done == 1
            ? t('1 report card computed.', '1 bulletin calculé.')
            : t('$done report cards computed.', '$done bulletins calculés.'),
      ),
      'publish' => (
        t('Publish the class', 'Publier la classe'),
        total == 1
            ? t(
                '1 report card will be visible to the family at once.',
                '1 bulletin sera immédiatement visible par la famille.',
              )
            : t(
                '$total report cards will be visible to families at once.',
                '$total bulletins seront immédiatement visibles par les familles.',
              ),
        t('Publish', 'Publier'),
        done == 1
            ? t('1 report card published.', '1 bulletin publié.')
            : t('$done report cards published.', '$done bulletins publiés.'),
      ),
      _ => (
        t('Prepare the PDFs', 'Préparer les PDF'),
        total == 1
            ? t('One PDF for the published report card.', 'Un PDF pour le bulletin publié.')
            : t(
                'One PDF for each of the $total published report cards.',
                'Un PDF pour chacun des $total bulletins publiés.',
              ),
        t('Prepare', 'Préparer'),
        done == 1
            ? t(
                '1 PDF requested. Find it under Documents.',
                '1 PDF demandé. Retrouvez-le dans Documents.',
              )
            : t(
                '$done PDFs requested. Find them under Documents.',
                '$done PDF demandés. Retrouvez-les dans Documents.',
              ),
      ),
    };
    return Inspector(
      title: title,
      subtitle: Text('${widget.group.name} · ${widget.term.s('name')}'),
      onClose: busy ? () {} : widget.bench.endAction,
      child: left == null
          ? _error() == null
                ? const LoadingState()
                : FailedState(message: _error()!, retry: _prepare)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (left.isEmpty && done == 0)
                  Text(t('Nothing is ready for this step.', 'Rien n’est prêt pour cette étape.'))
                else if (left.isEmpty)
                  Notice(finished, tone: Tone.ok, live: true)
                else
                  Text(question),
                if (_skipped() > 0) ...[
                  const SizedBox(height: Gap.sm),
                  Notice(
                    t(
                      '${_skipped()} are left out: their marks changed since, or a correction is waiting. Compute them again first.',
                      '${_skipped()} sont laissés de côté : leurs notes ont changé ou une correction est en attente. Recalculez-les d’abord.',
                    ),
                    tone: Tone.warn,
                  ),
                ],
                if (busy || done > 0) ...[
                  const SizedBox(height: Gap.md),
                  LinearProgressIndicator(value: total == 0 ? 0 : done / total),
                  const SizedBox(height: 4),
                  Text('$done / $total', style: context.type.labelSmall),
                ],
                if (_error() case final error?) ...[
                  const SizedBox(height: Gap.md),
                  Notice(error, tone: Tone.danger, live: true),
                ],
                const SizedBox(height: Gap.lg),
                Align(
                  alignment: Alignment.centerLeft,
                  child: left.isEmpty
                      ? OutlinedButton(
                          onPressed: _action == 'export'
                              ? () => widget.bench.act('documents')
                              : widget.bench.endAction,
                          child: Text(
                            _action == 'export'
                                ? t('See the documents', 'Voir les documents')
                                : t('Close', 'Fermer'),
                          ),
                        )
                      : BusyButton(
                          label: done > 0
                              ? t(
                                  'Continue with the ${left.length} left',
                                  'Continuer avec les ${left.length} restants',
                                )
                              : action,
                          busy: busy,
                          onPressed: _run,
                        ),
                ),
              ],
            ),
    );
  });
}
