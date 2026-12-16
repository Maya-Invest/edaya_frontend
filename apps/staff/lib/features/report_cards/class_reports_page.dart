import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/message_date.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/students/profile/student_profile_controller.dart';
import 'package:edaya_staff/features/students/documents/student_documents.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'class_reports_controller.dart';
import 'report_controller.dart';
import 'report.dart';
part 'report_page.dart';

extension _Text on StaffLabels {
  String report(String key) => switch (key) {
    'title' => t('Bulletins', 'Report cards'),
    'all' => t('Tous les statuts', 'All statuses'),
    'published' => t('Publié', 'Published'),
    'generated' || 'draft' => t('Généré', 'Generated'),
    'none' => t('À générer', 'Not generated'),
    'period' => t('Période', 'Period'),
    'annual' => t('Bulletin annuel', 'Annual report'),
    'average' => t('Moyenne', 'Average'),
    'rank' => t('Rang', 'Rank'),
    'generate' => t('Générer', 'Generate'),
    'batch' => t('Générer les bulletins manquants', 'Generate missing reports'),
    'export' => t('Exporter les bulletins publiés', 'Export published reports'),
    'publish' => t('Publier', 'Publish'),
    'pdf' => t('Demander le PDF', 'Request PDF'),
    'issued' => t('Demande de PDF enregistrée.', 'PDF requested.'),
    'saved' => t('Bulletin mis à jour.', 'Report updated.'),
    'stale' => t(
      'Ce bulletin a changé. Actualisez avant de continuer.',
      'This report changed. Refresh before continuing.',
    ),
    'failed' => t(
      'Échec de l’opération. Vérifiez et réessayez.',
      'Request failed. Check and retry.',
    ),
    'partial' => t(
      'Opération incomplète. Réessayez les éléments restants.',
      'Incomplete. Retry the remaining items.',
    ),
    'complete' => t('Traitement terminé.', 'Finished.'),
    'back' => t('Retour', 'Back'),
    'retry' => t('Réessayer', 'Retry'),
    'refresh' => t('Actualiser', 'Refresh'),
    'missing' => t(
      'Certaines valeurs manquent. Un tiret indique une valeur indisponible.',
      'A dash indicates an unavailable value.',
    ),
    'report-comments' => t('Appréciations par rubrique', 'Section comments'),
    'homeroom-comment' => t(
      'Appréciation du professeur principal',
      'Homeroom comment',
    ),
    'more' => t('Afficher la suite', 'Load more'),
    'history' => t('Historique de publication', 'Publication history'),
    _ => key,
  };
}

class _Select extends StatelessWidget {
  const _Select(this.label, this.selected, this.items, this.pick);
  final String label;
  final String? selected;
  final Map<String, String> items;
  final ValueChanged<String?>? pick;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 240,
    child: DropdownButtonFormField<String>(
      key: ValueKey((label, selected)),
      initialValue: items.containsKey(selected) ? selected : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final e in items.entries)
          DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: pick,
    ),
  );
}

class ClassReportsPage extends LScopedView<ClassReportsController> {
  const ClassReportsPage(this.group, {super.key});
  final String group;
  @override
  List<Object?> get args => [group];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<ClassReportsController>(
    () => ClassReportsController(scope.find<AppShellController>(), group),
  );
  @override
  Widget buildView(BuildContext context, ClassReportsController controller) {
    final c = controller, t = context.t, l = context.labels, r = l.report;
    if (!c.canLoad) return DeskEmpty(t('Aucune période.', 'No periods.'));
    return SingleChildScrollView(
      key: PageStorageKey(('reports', group)),
      child: DeskPage(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            _Select(r('period'), c.term, {
              for (final p in c.periods) p['id']: p['name'],
            }, c.interactive ? (v) => c.filter(period: v) : null),
            DeskCollectionToolbar(
              search: TextField(
                controller: c.field,
                enabled: c.interactive,
                onSubmitted: (value) => c.filter(query: value),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search, size: Desk.icon),
                  labelText: t('Rechercher un élève', 'Find student'),
                ),
              ),
              filter: _Select(
                t('Statut', 'Status'),
                c.status,
                {
                  for (final k in ['all', 'none', 'generated', 'published'])
                    k: r(k),
                },
                c.interactive ? (v) => c.filter(state: v) : null,
              ),
              summary: c.data == null
                  ? null
                  : t('${c.data!.total} élèves', '${c.data!.total} students'),
              primary: c.generate
                  ? FilledButton(
                      onPressed: c.interactive
                          ? () => c.prepare('generate')
                          : null,
                      child: Text(r('batch')),
                    )
                  : null,
              resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
              reset: c.status != 'all' && c.interactive
                  ? () => c.filter(state: 'all')
                  : null,
              menu: DeskCollectionMenu(
                label: t('Actions du tableau', 'Table actions'),
                commands: {
                  r('refresh'): c.interactive ? c.refresh : null,
                  if (c.export)
                    r('export'): c.interactive
                        ? () => c.prepare('export')
                        : null,
                },
              ),
            ),
            if (c.action != null)
              StaffDialog(
                scroll: true,
                onDismiss: c.cancel,
                child: DeskPanel(
                  children: [
                    Text(
                      c.selected ??
                          t(
                            'Toute la classe, tous filtres confondus',
                            'Entire class, regardless of filters',
                          ),
                      style: context.type.titleMedium,
                    ),
                    if (c.count > 0 || c.issue == 'complete')
                      Text('${c.done} / ${c.count}'),
                    if (c.busy) const LinearProgressIndicator(),
                    if (c.issue != null) Text(r(c.issue!)),
                    DeskGroup([
                      if (c.issue != 'complete')
                        FilledButton(
                          onPressed: c.busy ? null : () => c.run(l.language),
                          child: Text(
                            r(
                              c.issue != null
                                  ? 'retry'
                                  : c.action == 'generate'
                                  ? (c.selected == null ? 'batch' : 'generate')
                                  : c.selected == null
                                  ? 'export'
                                  : 'pdf',
                            ),
                          ),
                        ),
                      TextButton(
                        onPressed: c.busy ? null : c.cancel,
                        child: Text(r('back')),
                      ),
                    ]),
                  ],
                ),
              ),
            result(
              context,
              c,
              (book) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Desk.related,
                children: [
                  if (book.missing) Text(r('missing')),
                  if (book.items.isEmpty)
                    DeskEmpty(
                      t(
                        'Aucun élève pour ces filtres.',
                        'No matching students.',
                      ),
                    ),
                  for (final item in book.items) ...[
                    const Divider(height: 1),
                    _StudentRow(item),
                  ],
                  if (c.loading)
                    const LinearProgressIndicator()
                  else if (book.cursor != null)
                    OutlinedButton(
                      onPressed: c.more,
                      child: Text(r(c.issue == 'more' ? 'retry' : 'more')),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudentRow extends LView<ClassReportsController> {
  const _StudentRow(this.row);
  final Json row;
  @override
  Widget buildView(BuildContext context, ClassReportsController controller) {
    final c = controller, r = context.labels.report;
    final Json? report = row['report'];
    final published = report?['status'] == 'published';
    final open = report != null && c.can('REPORT_CARD_READ', row);
    return InkWell(
      onTap: open ? () => c.detail(row) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Desk.related),
        child: DeskGroup([
          SizedBox(
            width: 220,
            child: Text(row['studentName'], style: context.type.titleSmall),
          ),
          DeskStatus(r(report?['status'] ?? 'none'), tone: DeskTone.neutral),
          if (report != null) ...[
            Text(
              [
                reportedGrade(report),
                report['grading']?['mention']?['code'],
              ].nonNulls.join(' · '),
            ),
            Text("${r('rank')} · ${rank(report)}"),
          ],
          if (report == null && c.can('REPORT_CARD_GENERATE', row))
            TextButton(
              onPressed: () => c.prepare('generate', row),
              child: Text(r('generate')),
            ),
          if (published && c.can('REPORT_CARD_EXPORT', row))
            TextButton(
              onPressed: () => c.prepare('export', row),
              child: Text(r('pdf')),
            ),
          if (open)
            TextButton(
              onPressed: () => c.detail(row),
              child: Text(
                !published && c.can('REPORT_CARD_PUBLISH', row)
                    ? context.t('Vérifier et publier', 'Review and publish')
                    : context.t('Consulter', 'View'),
              ),
            ),
        ]),
      ),
    );
  }
}
