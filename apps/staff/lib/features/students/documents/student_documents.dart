import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../profile/student_profile_controller.dart';
import 'annual_report_controller.dart';
import 'student_documents_controller.dart';

class StudentDocuments extends LScopedView<StudentDocumentsController> {
  const StudentDocuments({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<StudentDocumentsController>(
        () =>
            StudentDocumentsController(scope.find<StudentProfileController>()),
      );
  @override
  Widget buildView(
    BuildContext context,
    StudentDocumentsController controller,
  ) {
    final c = controller, t = context.t, language = context.labels.language;

    final warning = t(
      'Les fichiers déjà téléchargés restent disponibles sur les appareils concernés.',
      'Previously downloaded copies remain on their devices.',
    );
    Widget form() {
      final key = c.generateKey, row = c.voidTarget;
      final labels = {
        'recipient': t('Destinataire', 'Recipient'),
        'date': t('Date et heure', 'Date and time'),
        'location': t('Lieu', 'Place'),
        'reason': t('Motif', 'Reason'),
      };
      final canSubmit = row != null || key != null && c.source(key) != null;
      return DeskPanel(
        children: [
          Text(
            row != null
                ? t('Annuler le document', 'Void document')
                : key == null
                ? t('Document indisponible', 'Document unavailable')
                : c.title(key, language),
            style: context.type.titleMedium,
          ),
          if (row != null)
            Text(
              [
                c.title(row['templateKey'], language),
                if (row['number'] != null) row['number'],
              ].join(' · '),
            ),
          Text(warning),
          if (!canSubmit)
            Text(
              t(
                'Vérifiez les données nécessaires et vos droits.',
                'Check the required records and your access.',
              ),
            ),
          for (final field
              in row != null
                  ? ['reason']
                  : key == convocationKey
                  ? convocationFields
                  : const <String>[])
            TextField(
              controller: c.fields[field],
              readOnly: c.busy,
              decoration: InputDecoration(labelText: labels[field]),
            ),
          if (c.invalid)
            Text(
              t('Renseignez tous les champs.', 'Complete all fields.'),
              style: TextStyle(color: context.colors.error),
            ),
          DeskGroup([
            TextButton(
              onPressed: c.busy ? null : c.close,
              child: Text(t('Retour', 'Back')),
            ),
            if (canSubmit)
              FilledButton(
                onPressed: c.busy ? null : () => c.save(language),
                style: row != null
                    ? FilledButton.styleFrom(
                        backgroundColor: context.colors.error,
                        foregroundColor: context.colors.onError,
                      )
                    : null,
                child: Text(
                  row != null
                      ? t('Confirmer l’annulation', 'Confirm void')
                      : t('Générer le PDF', 'Generate PDF'),
                ),
              ),
          ]),
        ],
      );
    }

    String status(Json copy) => switch (copy['status']) {
      'requested' => t('Demandé', 'Requested'),
      'rendering' => t('En préparation', 'Rendering'),
      'ready' => t('Disponible', 'Ready'),
      'failed' => t('Échec', 'Failed'),
      'preview' => t('Aperçu', 'Preview'),
      'voided' => t('Annulé', 'Voided'),
      'replaced' => t('Remplacé', 'Replaced'),
      _ => copy['status'] ?? '—',
    };
    Widget issuance(Json item) => DeskGroup([
      Text(
        [
          status(item),
          if (item['number'] != null) item['number'],
          if (item['createdAt'] != null)
            item['createdAt'].toString().split('T').first,
          if (item['failureCode'] != null) item['failureCode'],
          if (item['voidReason'] != null) item['voidReason'],
        ].join(' · '),
      ),
      if (c.canRun(item))
        TextButton(
          onPressed: c.busy ? null : () => c.run(item),
          child: Text(
            item['status'] == 'failed'
                ? t('Réessayer', 'Retry')
                : t('Télécharger', 'Download'),
          ),
        ),
      if (c.canVoid(item))
        TextButton(
          onPressed: c.busy ? null : () => c.revoke(item),
          child: Text(t('Annuler le document', 'Void document')),
        ),
    ]);
    Widget template(String key) {
      final copies = c.copies(key), canIssue = c.canIssue(key);
      final supported = c.generatable.contains(key);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.related,
        children: [
          DeskGroup([
            Text(
              key == annualKey
                  ? t('Bulletin annuel', 'Annual report card')
                  : c.title(key, language),
              style: context.type.titleMedium,
            ),
            if (key == annualKey && c.canPrepareAnnual)
              OutlinedButton(
                onPressed: c.busy
                    ? null
                    : () => c.profile.open('annual-report-card'),
                child: Text(t('Préparer', 'Prepare')),
              ),
            if (supported && canIssue && c.source(key) != null)
              OutlinedButton(
                onPressed: c.busy ? null : () => c.generate(key),
                child: Text(t('Générer', 'Generate')),
              ),
          ]),
          if (supported && !canIssue)
            Text(t('Autorisation requise.', 'Permission required.'))
          else if (supported && c.source(key) == null)
            Text(
              key == 'withdrawal-certificate.v1'
                  ? t(
                      'Un retrait d’inscription est nécessaire pour cette année.',
                      'A withdrawal is required for this year.',
                    )
                  : t(
                      'Données nécessaires manquantes pour cette année.',
                      'Required records are missing for this year.',
                    ),
            )
          else if (c.missingPhoto(key))
            Text(t('Ajoutez une photo au profil.', 'Add a profile photo.')),
          if (copies.isNotEmpty) issuance(copies.first),
          if (copies.length > 1) ...[
            DeskCollectionToolbar(
              heading: t('Versions précédentes', 'Earlier copies'),
              summary: context.labels.resultCount(copies.length - 1),
              expanded: c.expanded(key),
              onToggle: () => c.toggle(key),
            ),
            if (c.expanded(key))
              for (final item in copies.skip(1)) issuance(item),
          ],
        ],
      );
    }

    return result(
      context,
      c,
      (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.group,
        children: [
          if (c.busy) const LinearProgressIndicator(),
          if (c.failed)
            Text(
              t(
                'Opération impossible. Réessayez.',
                'Action failed. Try again.',
              ),
              style: TextStyle(color: context.colors.error),
            ),
          if (c.annual)
            StaffDialog(
              assistant: true,
              scroll: true,
              onDismiss: c.close,
              child: const AnnualReportForm(),
            ),
          if (c.form && !c.annual)
            StaffDialog(scroll: true, onDismiss: c.close, child: form()),
          DeskPanel(
            children: [
              Text(warning),
              DeskCollectionToolbar(
                summary: context.labels.resultCount(c.keys.length),
              ),
              if (c.keys.isEmpty)
                Text(
                  t('Aucun document disponible.', 'No documents available.'),
                ),
              for (final key in c.keys) ...[
                const Divider(height: 1),
                template(key),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class AnnualReportForm extends LScopedView<AnnualReportController> {
  const AnnualReportForm({super.key});
  @override
  void onConfigureScope(LevitScope scope) => scope.put<AnnualReportController>(
    () => AnnualReportController(scope.find<StudentProfileController>()),
  );
  @override
  Widget buildView(BuildContext context, AnnualReportController controller) {
    final c = controller, t = context.t;
    return result(
      context,
      c,
      (_) => DeskPanel(
        children: [
          Text(
            t('Bulletin annuel', 'Annual report card'),
            style: context.type.titleMedium,
          ),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: c.target,
            decoration: InputDecoration(
              labelText: t('Période de synthèse', 'Annual period'),
            ),
            items: [
              for (final p in c.periods)
                DropdownMenuItem(value: p['id'], child: Text(p['name'])),
            ],
            onChanged: c.busy ? null : c.select,
          ),
          Text(
            t(
              'Incluez les périodes de notation de l’année, sans autre période de synthèse.',
              'Include grading periods for the year and exclude other summary periods.',
            ),
          ),
          if (c.target != null)
            for (final p in c.periods.where((p) => p['id'] != c.target)) ...[
              if (!c.published)
                CheckboxListTile(
                  value: c.sources.contains(p['id']),
                  contentPadding: EdgeInsets.zero,
                  title: Text(p['name']),
                  onChanged: c.busy ? null : (v) => c.toggle(p['id'], v),
                ),
              if (c.sources.contains(p['id']))
                if (c.published)
                  Text("${p['name']} · ${c.weight(p['id'])}")
                else
                  TextField(
                    controller: c.fields[p['id']],
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (v) => c.change(p['id'], v),
                    decoration: InputDecoration(
                      labelText: t('Coefficient', 'Weight'),
                    ),
                  ),
            ],
          if (c.conflict)
            Text(
              t(
                'La période contient un bulletin incompatible.',
                'This period contains an incompatible report.',
              ),
            )
          else if (c.target != null && !c.valid && !c.busy)
            Text(
              t(
                'Choisissez des périodes publiées sans chevauchement, avec des notes à jour et des coefficients positifs.',
                'Choose published non-overlapping periods with current reports and positive weights.',
              ),
            ),
          if (c.review case final Json report) ...[
            Text(
              context.status(report['status']),
              style: context.type.titleSmall,
            ),
            for (final row in c.subjects(report))
              Text("${row['name']} · ${c.grade(row)}"),
            Text(
              "${t('Moyenne générale', 'Overall average')} · ${c.grade(report)}",
            ),
            if (!c.ready && !c.busy)
              Text(
                t(
                  'Vérifiez les sources et recalculez avant de publier.',
                  'Check source periods and recalculate before publishing.',
                ),
              ),
          ],
          if (c.busy) const LinearProgressIndicator(),
          if (c.failed)
            Text(
              t(
                'Opération impossible. Réessayez.',
                'Action failed. Try again.',
              ),
              style: TextStyle(color: context.colors.error),
            ),
          DeskGroup([
            TextButton(
              onPressed: c.busy ? null : c.close,
              child: Text(t('Retour', 'Back')),
            ),
            if (c.profile.can('REPORT_CARD_GENERATE'))
              OutlinedButton(
                onPressed: c.canCompute
                    ? () => c.submit('generate', context.labels.language)
                    : null,
                child: Text(t('Calculer les résultats', 'Calculate results')),
              ),
            if (c.canPublish)
              FilledButton(
                onPressed: () => c.submit('publish', context.labels.language),
                child: Text(t('Publier', 'Publish')),
              ),
            if (c.canIssue)
              FilledButton(
                onPressed: () => c.submit('issue', context.labels.language),
                child: Text(t('Générer le PDF', 'Generate PDF')),
              ),
          ]),
        ],
      ),
    );
  }
}
