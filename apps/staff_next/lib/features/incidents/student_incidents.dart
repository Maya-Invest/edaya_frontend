import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/documents.dart';
import '../students/student_file.dart';
import 'incident.dart';
import 'incident_forms.dart';

class StudentIncidents extends StatelessWidget {
  const StudentIncidents(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (file.can('DISCIPLINE_CREATE'))
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: FilledButton.tonal(
                onPressed: () => bench.act('incident'),
                child: Text(t('Report an incident', 'Signaler un incident')),
              ),
            ),
          ),
        Reads<List<Json>>(
          topics: const ['incidents'],
          load: () => loadIncidents(file.work, studentId: file.id),
          builder: (context, incidents) => incidents.isEmpty
              ? EmptyState(
                  icon: Icons.sentiment_satisfied_outlined,
                  title: t('No incident', 'Aucun incident'),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final row in incidents)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Gap.md),
                        child: Surface(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: Gap.sm,
                                runSpacing: 6,
                                children: [
                                  StatusPill(
                                    incidentKind(row.opt('kind'), t),
                                    tone: incidentTone(row.opt('kind')),
                                  ),
                                  IncidentStatus(row.opt('status')),
                                ],
                              ),
                              const SizedBox(height: Gap.sm),
                              Text(incidentTitle(row), style: context.type.titleSmall),
                              Text(
                                [
                                  lang.longDay(row.day('date')),
                                  for (final p in row.list('people'))
                                    if (p['studentId'] == file.id) incidentRole(p.opt('role'), t),
                                ].join(' · '),
                                style: context.type.bodySmall,
                              ),
                              const SizedBox(height: Gap.sm),
                              Text(row.s('description')),
                              const SizedBox(height: Gap.sm),
                              Wrap(
                                spacing: Gap.sm,
                                children: [
                                  TextButton(
                                    onPressed: () => context.nav.open(
                                      '/school/events/${Uri.encodeComponent(row.id)}',
                                    ),
                                    child: Text(t('Open the incident', 'Ouvrir l’incident')),
                                  ),
                                  if (file.work.yearId != null)
                                    AsyncButton(
                                      label: t('Report (PDF)', 'Rapport (PDF)'),
                                      icon: Icons.picture_as_pdf_outlined,
                                      onPressed: () => requestDocument(
                                        context,
                                        template: 'incident-report.v1',
                                        source: row.id,
                                        studentId: file.id,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        if (file.work.yearId != null) ...[
          SectionTitle(t('PDFs', 'PDF')),
          IssuedDocuments(
            where: {'studentId': file.id, 'academicYearId': file.work.yearId},
            only: (row) => row['templateKey'] == 'incident-report.v1',
            name: file.name,
          ),
        ],
      ],
    );
  }
}

Widget newStudentIncident(BuildContext context, Bench bench, StudentFile file) =>
    incidentForm(context, bench, student: file.student, classId: file.classId);
