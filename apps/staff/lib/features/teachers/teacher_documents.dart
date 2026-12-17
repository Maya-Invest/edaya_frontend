import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teacher_profile_controller.dart';
import 'teacher_documents_controller.dart';

class TeacherDocuments extends LScopedView<TeacherDocumentsController> {
  const TeacherDocuments({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeacherDocumentsController>(
        () =>
            TeacherDocumentsController(scope.find<TeacherProfileController>()),
      );
  @override
  Widget buildView(
    BuildContext context,
    TeacherDocumentsController controller,
  ) {
    final t = context.t, c = controller, language = context.labels.language;
    final title = c.title(TeacherDocumentsController.template, language);
    String status(String key) => switch (key) {
      'ready' => t('Prêt', 'Ready'),
      'failed' => t('Échec', 'Failed'),
      'requested' => t('Demandé', 'Requested'),
      'rendering' => t('En cours', 'Rendering'),
      'voided' => t('Annulé', 'Voided'),
      'superseded' => t('Remplacé', 'Replaced'),
      'preview' => t('Aperçu', 'Preview'),
      _ => key,
    };
    return result(
      context,
      c,
      (data) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          if (c.generating || c.voiding)
            StaffDialog(
              scroll: true,
              onDismiss: c.cancel,
              child: DeskPanel(
                children: [
                  if (c.generating) ...[
                    Text(
                      t('Générer un document', 'Generate document'),
                      style: context.type.titleMedium,
                    ),
                    Text(
                      c.hasTemplate
                          ? title
                          : t('Modèle indisponible.', 'Template unavailable.'),
                    ),
                    if (c.planning)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: c.busy ? null : c.plan,
                          child: Text(
                            t(
                              'Planifier l’emploi du temps',
                              'Open timetable planning',
                            ),
                          ),
                        ),
                      ),
                  ] else ...[
                    Text(
                      t('Annuler ce document ?', 'Void this document?'),
                      style: context.type.titleMedium,
                    ),
                    Text(
                      '${c.title(c.target!['templateKey'], language)} · ${c.target!['number'] ?? c.target!['id']}',
                    ),
                    TextField(
                      controller: c.reason,
                      readOnly: c.busy,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: t('Motif', 'Reason'),
                        errorText: c.invalid
                            ? t('Indiquez un motif.', 'Enter a reason.')
                            : null,
                      ),
                    ),
                  ],
                  Text(
                    t(
                      'Les fichiers déjà téléchargés ne peuvent pas être rappelés.',
                      'Files already downloaded cannot be recalled.',
                    ),
                  ),
                  if (c.failure != null)
                    Text(
                      c.noTimetable
                          ? t(
                              'Générez un emploi du temps avec au moins un cours attribué à cet enseignant.',
                              'Generate a timetable with at least one lesson assigned to this teacher.',
                            )
                          : t(
                              'Demande impossible. Vérifiez les données et réessayez.',
                              'Request failed. Check the details and try again.',
                            ),
                      style: TextStyle(color: context.colors.error),
                    ),
                  DeskGroup([
                    TextButton(
                      onPressed: c.busy ? null : c.cancel,
                      child: Text(t('Annuler', 'Cancel')),
                    ),
                    if (c.voiding || c.hasTemplate)
                      FilledButton(
                        onPressed: c.busy ? null : () => c.submit(language),
                        child: Text(
                          c.voiding
                              ? t('Confirmer l’annulation', 'Confirm void')
                              : t('Générer le PDF', 'Generate PDF'),
                        ),
                      ),
                  ]),
                ],
              ),
            ),
          ...[
            DeskCollectionToolbar(
              summary: context.labels.resultCount(data.history.length),
              primary: c.hasTemplate
                  ? FilledButton.icon(
                      onPressed: c.busy ? null : c.generate,
                      icon: const Icon(Icons.add),
                      label: Text(t('Générer', 'Generate')),
                    )
                  : null,
              menu: DeskCollectionMenu(
                label: t('Actions du tableau', 'Table actions'),
                commands: {
                  t('Actualiser', 'Refresh'): c.busy ? null : c.refresh,
                },
              ),
            ),
            if (data.history.isEmpty)
              Text(
                t(
                  'Aucun document pour cette année.',
                  'No documents for this school year.',
                ),
              ),
            if (c.failed)
              Text(
                t(
                  'Échec de l’opération. Réessayez.',
                  'Request failed. Try again.',
                ),
                style: TextStyle(color: context.colors.error),
              ),
            for (final row in data.history) ...[
              DeskGroup([
                Text(
                  c.title(row['templateKey'], language),
                  style: context.type.titleMedium,
                ),
                Text(status(row['status'])),
              ]),
              SelectableText(row['number'] ?? row['id']),
              if (row['failureCode'] != null && row['status'] == 'failed')
                Text(row['failureCode']),
              DeskGroup([
                TextButton.icon(
                  onPressed: () => c.toggle(row),
                  icon: Icon(
                    c.expanded(row) ? Icons.expand_less : Icons.expand_more,
                  ),
                  label: Text(t('Détails', 'Details')),
                ),
              ]),
              if (c.expanded(row)) ...[
                for (final item in {
                  t('Création', 'Created'): row['createdAt'],
                  t('Langue', 'Language'): row['locale'] == 'fr'
                      ? 'Français'
                      : 'English',
                  t('Version du modèle', 'Template version'):
                      row['templateVersion'],
                  t(
                    'Téléchargement famille',
                    'Family download',
                  ): row['familyDownload'] == true
                      ? t('Oui', 'Yes')
                      : t('Non', 'No'),
                  t('Remplace', 'Replaces'): row['replacesIssuanceId'],
                  t('Remplacé par', 'Replaced by'): row['replacedByIssuanceId'],
                  t('Annulation', 'Voided'): row['voidedAt'],
                  t('Motif', 'Reason'): row['voidReason'],
                }.entries)
                  if (item.value != null)
                    SelectableText('${item.key} · ${item.value}'),
              ],
              if (c.canDownload(row) ||
                  row['status'] == 'failed' ||
                  c.canVoid(row))
                DeskGroup([
                  if (c.canDownload(row) || row['status'] == 'failed')
                    OutlinedButton(
                      onPressed: c.busy ? null : () => c.run(row),
                      child: Text(
                        row['status'] == 'failed'
                            ? t('Réessayer', 'Retry')
                            : t('Télécharger le PDF', 'Download PDF'),
                      ),
                    ),
                  if (c.canVoid(row))
                    TextButton(
                      onPressed: c.busy ? null : () => c.remove(row),
                      child: Text(t('Annuler le document', 'Void document')),
                    ),
                ]),
              const Divider(),
            ],
          ],
          if (c.busy) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}
