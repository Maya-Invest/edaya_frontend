import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/message_date.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../tools_controller.dart';
import 'import_controller.dart';
import 'import_kind.dart';
import 'import_labels.dart';
import 'import_service.dart';
part 'import_rows.dart';

class ImportPage extends LScopedView<ImportController> {
  const ImportPage(this.batch, {super.key});
  final String? batch;
  @override
  List<Object?> get args => [batch];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<ImportController>(
    () =>
        ImportController(scope.find<ToolsController>(), batch, confirmDiscard),
  );
  @override
  Widget buildView(BuildContext context, ImportController controller) {
    final c = controller, t = context.t, l = context.labels, d = c.data;
    final step = c.step;
    final busy = c.busy;
    final collection =
        step == 'history' ||
        step == 'files' ||
        (d != null && (step == 'preview' || step == 'execution'));
    return SingleChildScrollView(
      key: ValueKey(batch),
      controller: c.scroll,
      child: DeskPage(
        reading: true,
        title: t('Importer des données', 'Import data'),
        primary: collection
            ? null
            : TextButton.icon(
                onPressed: busy ? null : c.tools.close,
                icon: const Icon(Icons.arrow_back, size: Desk.icon),
                label: Text(t('Outils', 'Tools')),
              ),
        refresh: collection || d == null && batch == null
            ? null
            : IconButton(
                tooltip: t('Actualiser', 'Refresh'),
                onPressed: busy ? null : c.refresh,
                icon: const Icon(Icons.refresh, size: Desk.icon),
              ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.group,
          children: [
            if (d != null)
              DeskGroup([
                Text(
                  c.years[c.draft.year] ?? c.draft.year,
                  style: context.type.titleSmall,
                ),
                Text(l.importWord(d.state)),
                Text(
                  l.timestamp(d.batch['createdAt']),
                  style: context.type.bodySmall,
                ),
              ]),
            DeskTabs(
              values: {for (final s in importSteps) s: l.importWord(s)},
              selected: step,
              onSelected: c.show,
            ),
            if (busy) const LinearProgressIndicator(),
            if (c.problem case final p?)
              Semantics(
                liveRegion: true,
                child: Text(
                  l.issue(p),
                  style: TextStyle(color: context.colors.error),
                ),
              ),
            if (c.settingsDirty && step != 'settings')
              Text(
                t(
                  'Enregistrez vos paramètres avant de continuer.',
                  'Save your settings before continuing.',
                ),
              ),
            if (c.uploads.isNotEmpty && step != 'files')
              Text(
                t(
                  'Des fichiers restent à envoyer.',
                  'Some files are waiting to upload.',
                ),
              ),
            if (step == 'history')
              const _History()
            else if (batch == null || d != null)
              switch (step) {
                'files' => const _Files(),
                'preview' || 'execution' => const _Review(),
                _ => const _Settings(),
              },
          ],
        ),
      ),
    );
  }
}

Widget _choice(
  String label,
  String value,
  Map<String, String> items,
  ValueChanged<String>? change,
) {
  return DropdownButtonFormField<String>(
    key: ValueKey((label, value)),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final item in items.entries)
        DropdownMenuItem(
          value: item.key,
          child: Text(item.value, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: change == null
        ? null
        : (next) {
            if (next != null) change(next);
          },
  );
}

class _Settings extends LView<ImportController> {
  const _Settings();
  @override
  Widget buildView(BuildContext context, ImportController controller) {
    final c = controller, t = context.t, l = context.labels;
    final draft = c.draft;
    final date = t(
      'Date effective des inscriptions',
      'Enrollment effective date',
    );
    final year = t('Année scolaire', 'School year');
    final mode = t('Enregistrements existants', 'Existing records');
    final edit = c.settingAllowed;
    if (c.years.isEmpty) {
      return Text(
        t(
          'Créez une année scolaire avant cet import.',
          'Create a school year before importing.',
        ),
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Desk.maxForm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            if (c.batchId == null)
              if (c.years.length > 1)
                _choice(
                  year,
                  draft.year,
                  c.years,
                  c.busy ? null : (v) => c.edit(year: v),
                )
              else
                Text(
                  '$year · ${c.years[draft.year]}',
                  style: context.type.titleSmall,
                ),
            if (edit) ...[
              _choice(mode, draft.mode, {
                for (final key in ['M', 'S', 'O']) key: l.importWord(key),
              }, c.busy ? null : (v) => c.edit(mode: v)),
              Text(
                '${l.modeHelp(draft.mode)} ${t("La colonne on_existing permet de changer ce choix par ligne.", "Use the on_existing column to override this choice for a row.")}',
                style: context.type.bodySmall,
              ),
              TextField(
                controller: c.dateInput,
                readOnly: c.busy,
                onChanged: (value) => c.edit(date: value),
                decoration: InputDecoration(
                  labelText: date,
                  hintText: t('AAAA-MM-JJ', 'YYYY-MM-DD'),
                  helperText: t('Facultatif', 'Optional'),
                  errorText: c.valid
                      ? null
                      : t('Date invalide', 'Invalid date'),
                ),
              ),
            ] else ...[
              Text('$mode · ${l.importWord(draft.mode)}'),
              if (draft.date.isNotEmpty) Text('$date · ${draft.date}'),
            ],
            DeskGroup([
              if (c.batchId == null || c.settingsDirty)
                FilledButton(
                  onPressed: c.busy || !c.valid || c.stale
                      ? null
                      : c.saveSettings,
                  child: Text(
                    c.batchId == null
                        ? t('Créer la session', 'Create session')
                        : t('Enregistrer', 'Save settings'),
                  ),
                )
              else
                FilledButton(
                  onPressed: c.busy ? null : () => c.show('files'),
                  child: Text(t('Choisir les fichiers', 'Continue to files')),
                ),
              if (c.batchId == null)
                TextButton(
                  onPressed: c.busy ? null : () => c.show('history'),
                  child: Text(t('Reprendre un import', 'Resume an import')),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _ImportMenu extends LView<ImportController> {
  const _ImportMenu(this.commands);
  final Map<String, VoidCallback?> commands;
  @override
  Widget buildView(BuildContext context, ImportController c) {
    final t = context.t;
    return DeskCollectionMenu(
      label: t('Actions du tableau', 'Table actions'),
      commands: {
        ...commands,
        if (c.batchId != null || c.step == 'history')
          t('Actualiser', 'Refresh'): c.busy ? null : c.refresh,
        t('Outils', 'Tools'): c.busy ? null : c.tools.close,
      },
    );
  }
}

class _Files extends LView<ImportController> {
  const _Files();
  @override
  Widget buildView(BuildContext context, ImportController controller) {
    final c = controller, t = context.t, l = context.labels;
    final kind = c.kind;
    final busy = c.busy;
    final d = c.data;
    final available =
        d?.files.values.where((file) => file['type'] == kind.key) ??
        const <Json>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.inset,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Desk.maxForm),
          child: c.uploads.isNotEmpty || c.replacement != null
              ? Text(l.dataKind(kind), style: context.type.titleMedium)
              : _choice(
                  t('Type de données', 'Data type'),
                  kind.key,
                  {for (final k in c.tools.kinds) k.key: l.dataKind(k)},
                  busy ? null : (v) => c.selectKind(ImportKind.parse(v)!),
                ),
        ),
        DeskCollectionToolbar(
          summary: d == null ? null : l.resultCount(d.files.length),
          primary: d == null
              ? FilledButton(
                  onPressed: busy ? null : () => c.show('settings'),
                  child: Text(t('Configurer la session', 'Set up session')),
                )
              : c.editable && c.uploads.isNotEmpty
              ? FilledButton(
                  onPressed: busy || c.settingsDirty ? null : c.upload,
                  child: Text(t('Envoyer les fichiers', 'Upload files')),
                )
              : d.files.isNotEmpty && c.replacement == null
              ? FilledButton(
                  onPressed: busy || c.dirty ? null : () => c.show('preview'),
                  child: Text(t('Voir l’aperçu', 'Review files')),
                )
              : c.editable
              ? FilledButton.icon(
                  onPressed: busy ? null : c.pick,
                  icon: const Icon(Icons.upload_file_outlined, size: Desk.icon),
                  label: Text(t('Choisir un fichier', 'Choose file')),
                )
              : null,
          menu: _ImportMenu({
            if (c.editable &&
                d != null &&
                d.files.isNotEmpty &&
                c.uploads.isEmpty &&
                c.replacement == null)
              t('Choisir un fichier', 'Choose file'): busy ? null : c.pick,
            if (c.editable && c.uploads.isNotEmpty)
              t('Retirer', 'Discard files'): busy ? null : c.discardFiles,
            for (final format in ['xlsx', 'csv'])
              '${t("Modèle", "Template")} ${format.toUpperCase()}': busy
                  ? null
                  : () => c.download('template', format),
            if (c.draft.year.isNotEmpty)
              t('Exporter les données existantes', 'Export existing data'): busy
                  ? null
                  : () => c.download('export', 'xlsx'),
          }),
        ),
        if (d != null && c.editable) ...[
          const Divider(height: 1),
          if (available.isNotEmpty && c.uploads.isEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Desk.maxForm),
              child: _choice(
                t('Destination', 'Destination'),
                c.replacement ?? '',
                {
                  '': t('Ajouter un fichier', 'Add a file'),
                  for (final f in available)
                    f['fileId']:
                        '${t("Remplacer", "Replace")} ${f["fileName"]}',
                },
                busy ? null : (v) => c.replaceFile(v.isEmpty ? null : v),
              ),
            ),
          if (c.uploads.isEmpty)
            Text(
              t(
                'CSV ou XLSX, 5 Mo maximum par fichier. Pour une correction, remplacez le fichier d’origine et conservez les identifiants de ligne.',
                'CSV or XLSX, up to 5 MB each. For corrections, replace the original file and keep the row IDs.',
              ),
              style: context.type.bodySmall,
            ),
          for (final file in c.uploads) Text(file.name),
        ],
        if (d != null && d.files.isNotEmpty) _FileList(d),
      ],
    );
  }
}

class _FileList extends LView<ImportController> {
  const _FileList(this.data, {this.reports = false});
  final ImportDetail data;
  final bool reports;
  @override
  Widget buildView(BuildContext context, ImportController controller) {
    final c = controller, l = context.labels;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        for (final file in data.files.values) ...[
          const Divider(height: 1),
          DeskGroup([
            Text(file['fileName'], style: context.type.titleSmall),
            Text(
              '${l.dataKind(ImportKind.parse(file["type"])!)} · v${file["revision"]}',
              style: context.type.bodySmall,
            ),
            if (reports)
              for (final format in ['csv', 'xlsx'])
                TextButton.icon(
                  onPressed: c.busy
                      ? null
                      : () =>
                            c.download('report', format, file: file['fileId']),
                  icon: const Icon(Icons.download, size: Desk.icon),
                  label: Text(
                    '${l.t("Corrections", "Corrections")} ${format.toUpperCase()}',
                  ),
                ),
          ]),
        ],
      ],
    );
  }
}

class _History extends LView<ImportController> {
  const _History();
  @override
  Widget buildView(BuildContext context, ImportController controller) {
    final c = controller, t = context.t, l = context.labels;
    final d = c.data;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        DeskCollectionToolbar(
          summary: l.resultCount(c.history.length),
          primary: d == null
              ? null
              : FilledButton(
                  onPressed: c.busy
                      ? null
                      : () => c.show(
                          d.state == 'draft'
                              ? 'files'
                              : d.validated
                              ? 'preview'
                              : 'execution',
                        ),
                  child: Text(t('Reprendre', 'Resume')),
                ),
          menu: _ImportMenu({
            if (d != null)
              t('Nouvelle session', 'New session'): c.busy
                  ? null
                  : () => c.openBatch(null),
          }),
        ),
        if (d != null && d.files.isNotEmpty) _FileList(d, reports: true),
        if (c.historyFailed)
          DeskGroup([
            Text(t('Historique indisponible.', 'History unavailable.')),
            TextButton(
              onPressed: c.busy ? null : c.loadHistory,
              child: Text(t('Réessayer', 'Retry')),
            ),
          ])
        else if (c.history.isEmpty && !c.busy)
          Text(t('Aucune session enregistrée.', 'No saved sessions.')),
        for (final b in c.history)
          if (b['id'] != c.batchId) ...[
            const Divider(height: 1),
            DeskGroup([
              Text(l.timestamp(b['createdAt']), style: context.type.titleSmall),
              Text(c.years[b['academicYearId']] ?? b['academicYearId']),
              Text(l.importWord(b['state'])),
              TextButton(
                onPressed: c.busy ? null : () => c.openBatch(b['id']),
                child: Text(t('Ouvrir', 'Open')),
              ),
            ]),
          ],
        if (c.older && c.history.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: c.busy ? null : () => c.loadHistory(extend: true),
              child: Text(t('Sessions précédentes', 'Older sessions')),
            ),
          ),
      ],
    );
  }
}
