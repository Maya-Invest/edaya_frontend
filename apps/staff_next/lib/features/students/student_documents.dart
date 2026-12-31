import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/documents.dart';
import '../shared/list_bench.dart';
import 'student_file.dart';

const _templates = [
  'schooling-certificate.v1',
  'enrollment-record.v1',
  'student-id-card.v1',
  'invoice.v1',
  'account-statement.v1',
  'payment-reminder.v1',
  'withdrawal-certificate.v1',
  'convocation.v1',
];

typedef _Sources = ({Set<String> offered, List<Json> placements, String? currency});

Future<_Sources> _sources(StudentFile file) async {
  final client = file.work.client;
  Future<List<Json>> templates() async {
    final answer = await client.requestRoute<Object?>(
      'POST',
      '/core/queries/list-document-templates',
      body: const {},
    );
    return rows(answer is Map ? answer['items'] : answer);
  }

  Future<String?> currency() async {
    if (file.work.yearId == null ||
        !file.can('PAYMENT_READ') && !file.can('FINANCIAL_REPORT_READ')) {
      return null;
    }
    try {
      return (await client.runQuery('get-student-finance-summary', {
        'studentId': file.id,
        'academicYearId': file.work.yearId,
      })).opt('currency');
    } on ApiError catch (error) {
      if (error.status == 401) rethrow;
      return null;
    }
  }

  final (offered, placements, money) = await (
    templates(),
    file.can('ENROLLMENT_READ')
        ? client
              .runQuery('get-student-placement-history', {'studentId': file.id})
              .then((data) => data.list('enrollments'))
              .catchError((Object _) => <Json>[], test: forbidden)
        : Future.value(const <Json>[]),
    currency(),
  ).wait;
  return (
    offered: {for (final row in offered) row.s('templateKey')},
    placements: [
      for (final p in placements)
        if (p['academicYearId'] == file.work.yearId) p,
    ],
    currency: money,
  );
}

/// What a document is made from. A reason comes back when it cannot be made.
({String? source, String? why}) _origin(
  StudentFile file,
  _Sources data,
  String template,
  String Function(String, String) t,
) {
  if (!file.can(documentRight(template))) {
    return (source: null, why: t('Not in your access', 'Hors de votre accès'));
  }
  Json? placed(bool Function(Json) test) => data.placements.where(test).firstOrNull;
  return switch (template) {
    'schooling-certificate.v1' || 'enrollment-record.v1' => (
      source: placed((p) => p['status'] != 'closed')?.id,
      why: t('The student has no class this year', 'L’élève n’a pas de classe cette année'),
    ),
    'withdrawal-certificate.v1' => (
      source: placed((p) => p['status'] == 'closed' && p['endReason'] == 'withdrawn')?.id,
      why: t('The student has not left the school', 'L’élève n’a pas quitté l’école'),
    ),
    'invoice.v1' || 'account-statement.v1' || 'payment-reminder.v1' => (
      source: data.currency == null ? null : '${file.account}:${data.currency}',
      why: t('No account this year', 'Aucun compte cette année'),
    ),
    'student-id-card.v1' => (
      source: (file.student.opt('photoUrl') ?? file.student.opt('photoAttachmentId')) == null
          ? null
          : file.id,
      why: t('Add a photo first', 'Ajoutez d’abord une photo'),
    ),
    _ => (source: file.id, why: null),
  };
}

class StudentDocuments extends StatelessWidget {
  const StudentDocuments(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    if (file.work.yearId == null) {
      return Notice(t('Open a school year first.', 'Ouvrez d’abord une année scolaire.'));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          t('Make a document', 'Établir un document'),
          children: [
            Reads<_Sources>(
              topics: const ['students', 'enrollments', 'money'],
              load: () => _sources(file),
              builder: (context, data) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Ruled(gap: 4, [
                    for (final template in _templates)
                      if (data.offered.contains(template))
                        if (_origin(file, data, template, t) case final origin)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TwoLine(
                                    documentName(template, t),
                                    origin.source == null ? origin.why : null,
                                  ),
                                ),
                                if (origin.source != null)
                                  template == 'convocation.v1'
                                      ? OutlinedButton(
                                          onPressed: () => bench.act('document', on: template),
                                          child: Text(t('Write', 'Rédiger')),
                                        )
                                      : AsyncButton(
                                          label: t('Make', 'Établir'),
                                          onPressed: () => requestDocument(
                                            context,
                                            template: template,
                                            source: origin.source!,
                                            studentId: file.id,
                                          ),
                                        ),
                              ],
                            ),
                          ),
                  ]),
                  if (file.can('REPORT_CARD_GENERATE') || file.can('REPORT_CARD_PUBLISH'))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => bench.act('annual'),
                        child: Text(t('Annual report card…', 'Bulletin annuel…')),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        SectionCard(
          t('Already made', 'Déjà établis'),
          children: [
            IssuedDocuments(
              where: {'studentId': file.id, 'academicYearId': file.work.yearId},
              name: file.name,
              canVoid: (row) =>
                  file.work.forStudent(
                    'DOCUMENT_VOID',
                    file.id,
                    row.opt('classGroupId') ?? file.classId,
                  ) &&
                  const {'ready', 'failed'}.contains(row['status']),
              onVoid: (row) => bench.act('void', on: row.id),
            ),
          ],
        ),
      ],
    );
  }
}

/// The summons is the only document with text of its own.
class DocumentForm extends StatelessWidget {
  const DocumentForm(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return FormPanel.on(
      bench,
      title: t('Summons', 'Convocation'),
      subtitle: Text(file.name),
      submit: t('Make the document', 'Établir le document'),
      done: t('Being prepared.', 'En préparation.'),
      draft: 'summons-${file.id}',
      items: [
        TextItem(
          'recipient',
          t('Who is invited', 'Personne convoquée'),
          hint: t('Mrs Kouassi', 'Mme Kouassi'),
          max: 200,
        ),
        PairItem(
          DateItem('day', t('Date', 'Date'), first: schoolToday(file.work)),
          TimeItem('time', t('Time', 'Heure')),
        ),
        TextItem('location', t('Place', 'Lieu'), max: 200),
        TextItem('reason', t('Reason', 'Motif'), lines: 4, max: 2000),
      ],
      onSubmit: (values) => sendDocumentRequest(
        context.session.run,
        file.work,
        context.lang.code,
        template: 'convocation.v1',
        source: file.id,
        studentId: file.id,
        fields: {
          'recipient': values.s('recipient'),
          'date': '${context.lang.longDay(values.s('day'))}, ${values.s('time')}',
          'location': values.s('location'),
          'reason': values.s('reason'),
        },
      ),
    );
  }
}
