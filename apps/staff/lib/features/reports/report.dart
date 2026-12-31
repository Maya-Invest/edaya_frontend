import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/class_context.dart';
import '../../core/scope.dart';

bool annualResult(Json row) => row.obj('aggregation')['source'] == 'report_cards';

bool _none(Json row, String key) => (row[key] as List? ?? const []).isEmpty;

/// Nothing changed since the card was computed.
bool upToDate(Json row) =>
    row['calculationStale'] != true &&
    _none(row, 'pendingAssessmentIds') &&
    _none(row, 'pendingCorrectionIds');

bool publishable(Json row) =>
    row['status'] == 'draft' &&
    row['revisedDraft'] == null &&
    upToDate(row) &&
    row['version'] is int &&
    row['gradingPolicyRevision'] is int &&
    row['reportConfigurationRevision'] is int;

/// What was read before publishing. The server refuses if any of it moved.
Json publishBody(Json row, String at) => {
  'id': row['id'],
  'studentId': row['studentId'],
  'periodId': row['periodId'],
  'publishedAt': at,
  'reviewedDraftVersion': row['version'],
  'reviewedGradingRevision': row['gradingPolicyRevision'],
  'reviewedReportConfigurationRevision': row['reportConfigurationRevision'],
};

bool _sameCard(Json a, Json b) => const [
  'id',
  'classGroupId',
  'studentId',
  'academicYearId',
  'periodId',
].every((k) => a[k] == b[k]);

/// Every line of a card with how deep it sits.
Iterable<(Json, int)> reportLines(Json card) sync* {
  Iterable<(Json, int)> visit(Json node, int depth) sync* {
    yield (node, depth);
    for (final child in node.list('subResults')) {
      yield* visit(child, depth + 1);
    }
  }

  for (final section in card.list('sectionResults')) {
    yield* visit(section, 0);
  }
}

String reportedGrade(Json row, Lang lang) {
  final grading = row.obj('grading');
  final value = grading.n('reportedValue') ?? grading.n('value');
  if (value != null && grading.n('maximum') != null) {
    return '${lang.number(value)} / ${lang.number(grading.n('maximum')!)}';
  }
  final raw = row.n('overallAverage') ?? row.n('average');
  return raw == null ? '—' : lang.number(num.parse(raw.toStringAsFixed(2)));
}

String reportRank(Json row) {
  final at = row['rank'], size = row['classSize'] ?? row['participantCount'];
  return at is int && at > 0 && size is int && size >= at ? '$at/$size' : '—';
}

/// The published card, or the draft that would replace it.
class ReportPick {
  ReportPick(this.stored, {required bool draft})
    : revision = stored['revisedDraft'] == null || !_sameCard(stored, stored.obj('revisedDraft'))
          ? null
          : stored.obj('revisedDraft'),
      showsDraft = draft && stored['revisedDraft'] != null;

  final Json stored;
  final Json? revision;
  final bool showsDraft;
  Json get visible => showsDraft && revision != null ? revision! : stored;
}

class ReportStatus extends StatelessWidget {
  const ReportStatus(this.card, {super.key});
  final Json card;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        card['status'] == 'published'
            ? StatusPill(t('Published', 'Publié'), tone: Tone.ok)
            : StatusPill(t('Draft', 'Brouillon'), tone: Tone.info),
        if (!upToDate(card))
          StatusPill(t('Marks changed since', 'Notes modifiées depuis'), tone: Tone.warn),
      ],
    );
  }
}

/// A report card as families receive it: totals, then every subject.
class ReportCard extends StatelessWidget {
  const ReportCard(this.card, {super.key, this.teachers = const {}});
  final Json card;
  final Map<String, String> teachers;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final attendance = card.obj('attendanceSummary');
    final mention = card.obj('grading').obj('mention').opt('label');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          t('Result', 'Résultat'),
          children: [
            Wrap(
              spacing: Gap.xxl,
              runSpacing: Gap.md,
              children: [
                _Total(t('Average', 'Moyenne'), reportedGrade(card, lang), detail: mention),
                _Total(t('Rank', 'Rang'), reportRank(card)),
                _Total(
                  t('Attendance', 'Présence'),
                  // A share between 0 and 1, which is also 0 when nothing was marked.
                  attendance.n('attendanceRate') == null || attendance.i('total') == 0
                      ? '—'
                      : '${lang.number((attendance.n('attendanceRate')! * 1000).round() / 10)} %',
                  detail: t(
                    '${attendance.i('absenceCount')} absent, ${attendance.i('lateCount')} late',
                    '${attendance.i('absenceCount')} absences, ${attendance.i('lateCount')} retards',
                  ),
                ),
                if (card.n('passThreshold') case final pass?)
                  _Total(t('Pass mark', 'Seuil de réussite'), lang.number(pass)),
              ],
            ),
          ],
        ),
        SectionCard(
          t('By subject', 'Par matière'),
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth > 560;
                return Column(
                  children: [
                    for (final (i, (line, depth)) in reportLines(card).indexed)
                      _Line(
                        line,
                        first: i == 0,
                        depth: depth,
                        wide: wide,
                        teacher: teachers[line['classSubjectId']],
                      ),
                  ],
                );
              },
            ),
          ],
        ),
        for (final (label, key) in [
          (t('Class teacher', 'Professeur principal'), 'teacherComment'),
          (t('Principal', 'Direction'), 'principalComment'),
        ])
          if (card.opt(key) case final text?) SectionCard(label, children: [SelectableText(text)]),
      ],
    );
  }
}

class _Total extends StatelessWidget {
  const _Total(this.label, this.value, {this.detail});
  final String label, value;
  final String? detail;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: context.type.labelSmall),
      Text(value, style: context.type.titleLarge!.copyWith(fontFeatures: tabular)),
      if (detail != null) Text(detail!, style: context.type.bodySmall),
    ],
  );
}

class _Line extends StatelessWidget {
  const _Line(
    this.row, {
    required this.first,
    required this.depth,
    required this.wide,
    this.teacher,
  });
  final Json row;
  final int depth;
  final bool wide, first;
  final String? teacher;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final module = row['sectionKind'] == 'module';
    final coefficient =
        row.n('coefficient') ?? row.n('explicitWeight') ?? row.n('contributingCoefficientSum');
    return Container(
      padding: EdgeInsets.only(left: depth * 18.0, top: 9, bottom: 9),
      decoration: BoxDecoration(
        border: first ? null : Border(top: BorderSide(color: context.ed.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  catalogLabel(row.s('name'), lang.code),
                  style: module
                      ? context.type.titleSmall!.copyWith(color: context.ed.primary)
                      : context.type.bodyMedium,
                ),
                if (teacher != null) Text(teacher!, style: context.type.labelSmall),
                if (row.opt('comment') case final text?)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(text, style: context.type.bodySmall),
                  ),
              ],
            ),
          ),
          if (wide) ...[
            _Num(coefficient == null ? '' : t('coef. ', 'coef. ') + lang.number(coefficient), 92),
            _Num(reportRank(row) == '—' ? '' : reportRank(row), 64),
          ],
          _Num(reportedGrade(row, lang), 96, strong: true),
        ],
      ),
    );
  }
}

class _Num extends StatelessWidget {
  const _Num(this.text, this.width, {this.strong = false});
  final String text;
  final double width;
  final bool strong;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Text(
      text,
      textAlign: TextAlign.end,
      style: (strong ? context.type.titleSmall : context.type.bodySmall)!.copyWith(
        fontFeatures: tabular,
      ),
    ),
  );
}

/// Who teaches each subject of a class, for the lines of a card. Without the
/// right to read staff the card simply has no names.
Future<Map<String, String>> teachersOf(Workspace work, Iterable<Json> cards) async {
  final offerings = {
    for (final card in cards)
      for (final (line, _) in reportLines(card)) ?line.opt('classSubjectId'),
  };
  if (offerings.isEmpty || !work.can('STAFF_READ')) return const {};
  try {
    final pairs = [
      for (final row in await work.client.teacherAssignments.listAll({
        'academicYearId': work.yearId,
        'status': 'active',
        'classSubjectId': {r'$in': offerings.toList()},
      }))
        if (row['kind'] == 'subject') row,
    ];
    if (pairs.isEmpty) return const {};
    final names = {
      for (final row in await work.client.teachers.listAll({
        'schoolId': work.schoolId,
        'id': {r'$in': pairs.map((p) => p['teacherId']).toSet().toList()},
      }))
        if (row['isActive'] == true) row.id: personName(row),
    };
    return {
      for (final id in offerings)
        if ({
              for (final p in pairs)
                if (p['classSubjectId'] == id) ?names[p['teacherId']],
            }
            case final people when people.isNotEmpty)
          id: people.join(', '),
    };
  } on ApiError catch (error) {
    if (const {403, 404}.contains(error.status)) return const {};
    rethrow;
  }
}

/// Computes or publishes one card. Both answer with the new version.
Future<void> computeReport(
  BuildContext context, {
  required String studentId,
  required String periodId,
  Json? stored,
  bool quiet = false,
}) => context.session.run('generate-report-card-result', {
  // One card per student and term, whoever computes it first.
  'id': stored?.id ?? 'rcr-$studentId-$periodId',
  'studentId': studentId,
  'periodId': periodId,
  'generatedAt': context.session.momentOf('report-$studentId-$periodId-${stored?['version']}'),
}, touches: quiet ? const [] : const ['reports']);

/// Comments of the class teacher and of each subject, in one form. Only what
/// changed is sent.
FormValues commentValues(Json card) => {
  'home': card.s('teacherComment'),
  for (final (line, _) in reportLines(card))
    if (line.opt('sectionId') != null) 'section:${line['sectionId']}': line.s('comment'),
};

List<FormItem> commentItems(BuildContext context, Json card) => [
  TextItem(
    'home',
    context.t('Class teacher', 'Professeur principal'),
    initial: card.s('teacherComment'),
    required: false,
    lines: 3,
    max: 2000,
  ),
  for (final (line, _) in reportLines(card))
    if (line.opt('sectionId') != null)
      TextItem(
        'section:${line['sectionId']}',
        catalogLabel(line.s('name'), context.lang.code),
        initial: line.s('comment'),
        required: false,
        lines: 2,
        max: 2000,
      ),
];

Future<void> saveComments(BuildContext context, Json card, FormValues values) async {
  final before = commentValues(card);
  final session = context.session;
  var version = card['version'];
  final sections = [
    for (final e in before.entries)
      if (e.key.startsWith('section:') && values.s(e.key) != e.value)
        {'sectionId': e.key.substring(8), 'comment': values.opt(e.key)},
  ];
  if (sections.isNotEmpty) {
    final saved = await session.run('write-report-card-section-comments', {
      'id': card['id'],
      'expectedVersion': version,
      'sections': sections,
    });
    version = saved['version'] ?? version;
  }
  if (values.s('home') != before['home']) {
    await session.run('write-homeroom-report-comment', {
      'id': card['id'],
      'expectedVersion': version,
      'teacherComment': values.s('home'),
    });
  }
  session.touch(const ['reports']);
}
