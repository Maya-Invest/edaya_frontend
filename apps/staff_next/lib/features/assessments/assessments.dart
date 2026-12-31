import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../app/places.dart';
import '../../core/class_context.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_period.dart';
import '../../core/scope.dart';
import '../classes/class_head.dart';
import '../shared/list_bench.dart';
import '../shared/terms.dart';
import '../timetable/lesson_forms.dart' show decimalOf;
import 'assessment.dart';
import 'assessment_form.dart';
import 'mark_sheet.dart';

String kindName(String? kind, Translate t) => switch (kind) {
  'quiz' => t('In class', 'En classe'),
  'homework' => t('Homework', 'Devoir à la maison'),
  'project' => t('Project', 'Projet'),
  _ => t('Other', 'Autre'),
};

/// Everything a class was assessed on in a term. Opening one goes straight to
/// its marks.
class AssessmentsPage extends StatelessWidget {
  const AssessmentsPage(this.classId, {super.key});
  final String classId;

  static Json rowOf(Assessment item) => {
    ...item.row,
    'subject': item.subject,
    'date': item.date,
    'done': item.count,
    'expected': item.total,
    'average': item.stats.average,
    'updating': item.stats.updating,
    'outOf': item.stats.maximum,
  };

  static (String, Tone) state(Json row, Translate t) {
    final done = row['done'] as int?, expected = row.i('expected');
    if (row['marksStatus'] == 'submitted') return (t('Submitted', 'Transmises'), Tone.ok);
    if (done == null) return (t('Marks hidden', 'Notes masquées'), Tone.neutral);
    if (done == 0) return (t('To mark', 'À noter'), Tone.neutral);
    if (done < expected) return (t('In progress', 'En cours'), Tone.warn);
    return row['kind'] == 'homework'
        ? (t('All handed in', 'Tous rendus'), Tone.ok)
        : (t('To submit', 'À transmettre'), Tone.info);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    if (schoolPeriods(work).isEmpty) {
      return Workbench(
        title: t('Assessments', 'Évaluations'),
        above: ClassHead(classId, ClassTab.evaluations),
        body: const NoTerms(),
      );
    }
    return ListBench(
      base: '/classes/${Uri.encodeComponent(classId)}/evaluations',
      title: t('Assessments', 'Évaluations'),
      above: ClassHead(classId, ClassTab.evaluations),
      byPath: true,
      wide: true,
      topics: const ['assessments', 'grades'],
      search: t('Title or subject', 'Intitulé ou matière'),
      load: (query) async {
        final book = await AssessmentBook.load(work, classId, termOf(work, query['periodId'])!);
        return ListPage.all(
          [for (final item in book.items) rowOf(item)],
          query,
          extra: book,
          search: (row) => [
            row['title'],
            row['subject'],
            catalogLabel(row.s('subject'), lang.code),
          ],
          where: (row) =>
              (query['kind'] == null || row['kind'] == query['kind']) &&
              (query['subject'] == null || row['classSubjectId'] == query['subject']),
        );
      },
      labelOf: (row) => row.s('title'),
      emptyTitle: t('No assessment this term', 'Aucune évaluation sur cette période'),
      emptyIcon: Icons.assignment_outlined,
      intro: (context, bench, page) =>
          page?.extra is AssessmentBook && (page!.extra! as AssessmentBook).locked
          ? Notice(
              t(
                'This term is closed. Its assessments can be read but not changed.',
                'Cette période est clôturée. Ses évaluations sont consultables mais plus modifiables.',
              ),
            )
          : null,
      actions: (context, bench, page) => [
        if (page?.extra case final AssessmentBook book when book.available.isNotEmpty)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('New assessment', 'Nouvelle évaluation')),
          ),
      ],
      filters: (context, bench) => [
        TermSwitch(bench),
        ChoiceFilter<String>(
          label: t('Type', 'Type'),
          value: bench.filterOrNull('kind'),
          options: {for (final kind in assessmentKinds) kind: kindName(kind, t)},
          onChanged: (value) => bench.setFilter({'kind': value}),
        ),
        if (bench.page().lastValue?.extra case final AssessmentBook book)
          ChoiceFilter<String>(
            label: t('Subject', 'Matière'),
            value: bench.filterOrNull('subject'),
            options: {
              for (final e in book.offerings.entries)
                e.key: catalogLabel(e.value.s('name'), lang.code),
            },
            onChanged: (value) => bench.setFilter({'subject': value}),
          ),
      ],
      csvName: 'evaluations',
      csv: [
        (t('Title', 'Intitulé'), (r) => r['title']),
        (t('Subject', 'Matière'), (r) => r['subject']),
        (t('Type', 'Type'), (r) => kindName(r.opt('kind'), t)),
        (t('Date', 'Date'), (r) => r['date']),
        (t('Due', 'Échéance'), (r) => civilDay(r.opt('dueAt'))),
        (t('Marked', 'Notés'), (r) => r['done']),
        (t('Students', 'Élèves'), (r) => r['expected']),
        (t('Average', 'Moyenne'), (r) => r['average']),
      ],
      columns: [
        Col(
          label: t('Assessment', 'Évaluation'),
          flex: 4,
          cell: (_, r) => TwoLine(
            r.s('title'),
            [
              if (r['subject'] != r['title']) catalogLabel(r.s('subject'), lang.code),
              kindName(r.opt('kind'), t),
            ].join(' · '),
          ),
        ),
        Col(
          label: t('Date', 'Date'),
          width: 110,
          from: 380,
          cell: (_, r) => Cell(lang.date(r.s('date'), utc: true)),
        ),
        Col(
          label: t('Marked', 'Notés'),
          width: 90,
          end: true,
          from: 560,
          cell: (_, r) => Cell(r['done'] == null ? '—' : '${r['done']} / ${r['expected']}'),
        ),
        Col(
          label: t('Average', 'Moyenne'),
          width: 100,
          end: true,
          from: 640,
          cell: (_, r) => Cell(averageOf(r, lang)),
        ),
        Col(
          label: t('Marks', 'Notes'),
          width: 130,
          from: 400,
          cell: (_, r) {
            final (label, tone) = state(r, t);
            return StatusPill(label, tone: tone);
          },
        ),
      ],
      panel: (context, bench, id, row) {
        final book = bench.page().lastValue?.extra as AssessmentBook?;
        if (book == null) return null;
        if (id == null) {
          return bench.action == 'new' && book.available.isNotEmpty
              ? AssessmentForm(bench, book)
              : null;
        }
        final item = book.find(id);
        if (item == null) return _ElsewhereInYear(bench, classId, id);
        return switch (bench.action) {
              'edit' when book.manages(row?.s('classSubjectId') ?? item.row.s('classSubjectId')) =>
                AssessmentForm(bench, book, item: item),
              _ => null,
            } ??
            MarkSheet(key: ValueKey(id), bench: bench, book: book, item: item);
      },
    );
  }
}

String averageOf(Json row, Lang lang) {
  if (row['kind'] == 'homework') return '—';
  if (row['updating'] == true) return lang.t('Updating…', 'Calcul…');
  final value = decimalOf(row.s('average'));
  return value == null ? '—' : '${lang.number(value)} / ${lang.number(row['outOf'] as num)}';
}

/// A link that names an assessment without its term still opens it.
class _ElsewhereInYear extends StatelessWidget {
  const _ElsewhereInYear(this.bench, this.classId, this.id);
  final Bench bench;
  final String classId, id;

  Future<String?> _find(Workspace work) async {
    final shown = termOf(work, bench.filterOrNull('periodId'))?.id;
    for (final term in schoolPeriods(work).reversed) {
      if (term.id == shown) continue;
      final book = await AssessmentBook.load(work, classId, term);
      if (book.find(id) != null) return term.id;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => Reads<String?>(
    key: ValueKey(id),
    load: () => _find(context.work),
    waiting: Inspector(title: '', onClose: bench.close, child: const LoadingState()),
    failed: (context, error, retry) => ReadFailure(bench, error, retry),
    builder: (context, term) {
      if (term == null) return MissingRecord(bench);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && bench.selectedId == id) context.nav.set({'periodId': term});
      });
      return Inspector(title: '', onClose: bench.close, child: const LoadingState());
    },
  );
}
