import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/scope.dart';
import 'documents.dart';

/// Prepares one kind of document and keeps the ones already made at hand.
class DocumentPanel extends StatelessWidget {
  const DocumentPanel(
    this.bench, {
    super.key,
    required this.template,
    required this.source,
    required this.name,
    this.classId,
    this.teacherId,
    this.periodId,
    this.classSubjectId,
    this.detail,
    this.lead,
    this.ready = true,
  });
  final Bench bench;
  final String template, source, name;
  final String? classId, teacherId, periodId, classSubjectId, detail;
  final Widget? lead;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Inspector(
      cards: true,
      title: documentName(template, t),
      subtitle: Text(name),
      onClose: bench.endAction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            t('New PDF', 'Nouveau PDF'),
            children: [
              if (detail != null) Text(detail!, style: context.type.bodySmall),
              ?lead,
              const SizedBox(height: Gap.md),
              Align(
                alignment: Alignment.centerLeft,
                child: AsyncButton(
                  label: t('Prepare a PDF now', 'Préparer un PDF maintenant'),
                  icon: Icons.picture_as_pdf_outlined,
                  primary: true,
                  onPressed: !ready
                      ? null
                      : () => requestDocument(
                          context,
                          template: template,
                          source: source,
                          classId: classId,
                          teacherId: teacherId,
                          periodId: periodId,
                          classSubjectId: classSubjectId,
                        ),
                ),
              ),
            ],
          ),
          SectionCard(
            t('Already prepared', 'Déjà préparés'),
            children: [
              IssuedDocuments(
                where: {'sourceId': source, 'academicYearId': context.work.yearId},
                only: (row) => row['templateKey'] == template,
                name: name,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
