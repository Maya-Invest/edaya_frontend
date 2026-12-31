import 'dart:async';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/documents.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import 'list_bench.dart';

/// The right each kind of document asks for.
String documentRight(String template) => switch (template) {
  'report-card.v1' || 'annual-report-card.v1' => 'REPORT_CARD_EXPORT',
  'annual-transcript.v1' => 'REPORT_CARD_READ',
  'invoice.v1' ||
  'payment-reminder.v1' ||
  'receipt.v1' ||
  'settlement-quittance.v1' => 'PAYMENT_READ',
  'account-statement.v1' => 'FINANCIAL_REPORT_READ',
  'class-roster.v1' => 'CLASS_READ',
  'teacher-timetable.v1' || 'class-timetable.v1' => 'TIMETABLE_READ',
  'logbook.v1' => 'CLASS_LOGBOOK_READ',
  'attendance-sheet.v1' => 'ATTENDANCE_READ',
  'incident-report.v1' => 'DISCIPLINE_READ',
  _ => 'STUDENT_READ',
};

String documentName(String template, String Function(String, String) t) => switch (template) {
  'report-card.v1' => t('Report card', 'Bulletin'),
  'annual-report-card.v1' => t('Annual report card', 'Bulletin annuel'),
  'annual-transcript.v1' => t('Transcript', 'Relevé de notes annuel'),
  'schooling-certificate.v1' => t('Schooling certificate', 'Certificat de scolarité'),
  'enrollment-record.v1' => t('Enrolment record', 'Fiche d’inscription'),
  'student-id-card.v1' => t('ID card', 'Carte d’élève'),
  'invoice.v1' => t('Invoice', 'Facture'),
  'account-statement.v1' => t('Account statement', 'Relevé de compte'),
  'payment-reminder.v1' => t('Payment reminder', 'Rappel de paiement'),
  'receipt.v1' => t('Receipt', 'Reçu'),
  'settlement-quittance.v1' => t('Settlement receipt', 'Quittance'),
  'withdrawal-certificate.v1' => t('Withdrawal certificate', 'Certificat de radiation'),
  'convocation.v1' => t('Summons', 'Convocation'),
  'class-roster.v1' => t('Class list', 'Liste de classe'),
  'class-timetable.v1' => t('Class timetable', 'Emploi du temps de la classe'),
  'teacher-timetable.v1' => t('Teacher timetable', 'Emploi du temps de l’enseignant'),
  'logbook.v1' => t('Class logbook', 'Cahier de textes'),
  'attendance-sheet.v1' => t('Attendance sheet', 'Feuille d’appel'),
  'incident-report.v1' => t('Incident report', 'Rapport d’incident'),
  _ => template,
};

const _moving = {'requested', 'rendering'};

/// Asks for a document and says where to find it.
Future<bool> requestDocument(
  BuildContext context, {
  required String template,
  required String source,
  String? studentId,
  String? classId,
  String? teacherId,
  String? periodId,
  String? classSubjectId,
  Json? fields,
}) {
  final session = context.session;
  final work = context.work;
  final locale = context.lang.code;
  return runNow(
    context,
    () => sendDocumentRequest(
      session.run,
      work,
      locale,
      template: template,
      source: source,
      studentId: studentId,
      classId: classId,
      teacherId: teacherId,
      periodId: periodId,
      classSubjectId: classSubjectId,
      fields: fields,
    ),
    done: context.t(
      'Being prepared. It appears below when ready.',
      'En préparation. Le document apparaît ci-dessous une fois prêt.',
    ),
  );
}

typedef SendCommand = Future<Json> Function(String command, Json body, {Iterable<String> touches});

Future<void> sendDocumentRequest(
  SendCommand send,
  Workspace work,
  String locale, {
  required String template,
  required String source,
  String? studentId,
  String? classId,
  String? teacherId,
  String? periodId,
  String? classSubjectId,
  Json? fields,
}) => send(
  'request-document-issuance',
  {
    'templateKey': template,
    'sourceId': source,
    'academicYearId': work.yearId,
    'locale': locale,
    'studentId': ?studentId,
    'classGroupId': ?classId,
    'teacherId': ?teacherId,
    'academicPeriodId': ?periodId,
    'classSubjectId': ?classSubjectId,
    'staffFields': ?fields,
  },
  touches: const ['documents'],
);

/// Documents already asked for. While one is being prepared the list keeps
/// itself up to date.
class IssuedDocuments extends StatefulWidget {
  const IssuedDocuments({
    super.key,
    required this.where,
    this.only,
    this.onVoid,
    this.canVoid,
    this.empty,
    this.name,
    this.nameOf,
  });

  /// What the server filters on.
  final Json where;
  final bool Function(Json row)? only;
  final void Function(Json row)? onVoid;
  final bool Function(Json row)? canVoid;
  final String? empty;

  /// The start of the downloaded file's name.
  final String? name;

  /// Whose document each row is, when the list holds several people's.
  final String? Function(Json row)? nameOf;

  @override
  State<IssuedDocuments> createState() => _IssuedDocumentsState();
}

class _IssuedDocumentsState extends State<IssuedDocuments> with LevitStateMixin {
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<List<Json>> _load(BuildContext context) async {
    _poll?.cancel();
    final session = context.session;
    final work = context.work;
    final answer = await work.client.requestRoute<Object?>(
      'POST',
      '/core/queries/list-document-issuances',
      body: widget.where,
    );
    final found = [
      for (final row in rows(answer is Map ? answer['items'] : answer))
        if (widget.only?.call(row) ?? true) row,
    ]..sort((a, b) => b.s('createdAt').compareTo(a.s('createdAt')));
    if (mounted && found.any((r) => _moving.contains(r['status']))) {
      _poll = Timer(const Duration(seconds: 5), () {
        if (mounted) session.touch(const ['documents']);
      });
    }
    return found;
  }

  @override
  Widget build(BuildContext context) => Reads<List<Json>>(
    key: ValueKey(widget.where.toString()),
    topics: const ['documents'],
    load: () => _load(context),
    builder: (context, found) => found.isEmpty
        ? Text(
            widget.empty ?? context.t('No documents yet.', 'Aucun document pour le moment.'),
            style: context.type.bodySmall,
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final row in found)
                IssuedDocument(
                  row,
                  name: widget.nameOf?.call(row) ?? widget.name,
                  title: widget.nameOf?.call(row),
                  onVoid: widget.canVoid?.call(row) ?? false ? () => widget.onVoid!(row) : null,
                ),
            ],
          ),
  );
}

class IssuedDocument extends StatelessWidget {
  const IssuedDocument(this.row, {super.key, this.onVoid, this.name, this.title});
  final Json row;
  final VoidCallback? onVoid;
  final String? name;

  /// Shown instead of the kind of document.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final status = row.s('status');
    final template = row.s('templateKey');
    final work = context.work;
    final allowed = row.opt('studentId') == null
        ? work.can(documentRight(template))
        : work.forStudent(documentRight(template), row.s('studentId'), row.opt('classGroupId')) ||
              work.can(documentRight(template));
    final (label, tone) = switch (status) {
      'requested' || 'rendering' => (t('Being prepared', 'En préparation'), Tone.info),
      'ready' => (t('Ready', 'Prêt'), Tone.ok),
      'preview' => (t('Preview', 'Aperçu'), Tone.info),
      'failed' => (t('Failed', 'Échec'), Tone.danger),
      'voided' => (t('Cancelled', 'Annulé'), Tone.neutral),
      'superseded' => (t('Replaced', 'Remplacé'), Tone.neutral),
      _ => (status, Tone.neutral),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Gap.md,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 220, maxWidth: 460),
            child: TwoLine(
              title ?? documentName(template, t),
              [
                ?row.opt('number'),
                if (row['createdAt'] != null) lang.dateTime(schoolTime(work, row.opt('createdAt'))),
                if (row['locale'] == 'en') 'English' else 'Français',
                ?row.opt('voidReason'),
              ].join(' · '),
            ),
          ),
          Wrap(
            spacing: Gap.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusPill(label, tone: tone),
              if (allowed && const {'ready', 'preview'}.contains(status))
                AsyncButton(
                  label: t('Download', 'Télécharger'),
                  icon: Icons.download,
                  onPressed: () => runNow(
                    context,
                    () => downloadIssuance(
                      context.session,
                      row.id,
                      [documentName(template, t), ?name].join(' '),
                    ),
                    done: t('Downloaded.', 'Téléchargé.'),
                  ),
                ),
              if (allowed && status == 'failed')
                AsyncButton(
                  label: t('Try again', 'Réessayer'),
                  icon: Icons.refresh,
                  onPressed: () => runNow(
                    context,
                    () => context.session.run(
                      'retry-document-issuance',
                      {'issuanceId': row.id},
                      touches: const ['documents'],
                    ),
                    done: t('Being prepared again.', 'À nouveau en préparation.'),
                  ),
                ),
              if (onVoid != null)
                TextButton(onPressed: onVoid, child: Text(t('Cancel it', 'Annuler le document'))),
            ],
          ),
        ],
      ),
    );
  }
}

/// Cancels a document that was issued by mistake.
Widget voidDocument(BuildContext context, Bench bench, String name) {
  final t = context.t;
  final id = bench.subject;
  return FormPanel.on(
    bench,
    title: t('Cancel this document', 'Annuler ce document'),
    subtitle: Text(name),
    submit: t('Cancel the document', 'Annuler le document'),
    danger: true,
    done: t('Document cancelled.', 'Document annulé.'),
    items: [
      NoteItem(
        t(
          'Copies already printed or sent stay out there. This one is marked as cancelled and can no longer be downloaded.',
          'Les copies déjà imprimées ou envoyées restent en circulation. Celui-ci est marqué annulé et ne peut plus être téléchargé.',
        ),
        tone: Tone.warn,
      ),
      TextItem.reason(t('Reason', 'Motif')),
    ],
    onSubmit: (values) async {
      if (id == null) throw Refusal(t('Choose a document.', 'Choisissez un document.'));
      await context.session.run(
        'void-document-issuance',
        {'issuanceId': id, 'reason': values.s('reason')},
        touches: const ['documents'],
      );
    },
  );
}
