import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/browser.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/stages.dart';
import 'import_desk.dart';
import 'import_kind.dart';
import 'import_rows.dart';
import 'import_service.dart';
import 'import_text.dart';

/// Brings spreadsheets into the school, checked row by row before anything
/// is saved.
class ImportsPage extends StatelessWidget {
  const ImportsPage({super.key});

  static Future<List<Json>> _history(ImportService service) async {
    final found = <String, Json>{};
    String? before;
    // Read back to the first import, a hundred at a time.
    while (found.length < 2000) {
      final page = await service.history(before: before);
      final fresh = page.where((row) => !found.containsKey(row.id)).toList();
      found.addAll({for (final row in fresh) row.id: row});
      if (fresh.isEmpty || page.length < 100) break;
      before = page.last.id;
    }
    return [...found.values];
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final service = ImportService(work);
    return ListBench(
      base: '/configuration/tools/imports',
      title: t('Imports', 'Imports'),
      byPath: true,
      wideFor: (bench) => bench.selectedId != null,
      topics: const ['imports'],
      load: (query) async => ListPage.all(
        await _history(service),
        query,
        where: (row) =>
            (query['state'] ?? row['state']) == row['state'] &&
            (query['by'] == null || service.owns(row)),
      ),
      labelOf: (row) => t(
        'Import of ${lang.dateTime(schoolTime(work, row.opt('createdAt')))}',
        'Import du ${lang.dateTime(schoolTime(work, row.opt('createdAt')))}',
      ),
      emptyIcon: Icons.upload_file_outlined,
      emptyTitle: t('No import yet', 'Aucun import pour le moment'),
      emptyDetail: t(
        'Fill in a template with your students, classes or payments. Every row is checked before anything is saved.',
        'Remplissez un modèle avec vos élèves, classes ou paiements. Chaque ligne est vérifiée avant tout enregistrement.',
      ),
      emptyAction: (_, bench) => FilledButton(
        onPressed: bench.create,
        child: Text(t('Start an import', 'Commencer un import')),
      ),
      actions: (context, bench, _) => [
        OutlinedButton.icon(
          onPressed: () => bench.act('templates'),
          icon: const Icon(Icons.download_outlined, size: 18),
          label: Text(t('Templates', 'Modèles')),
        ),
        FilledButton.icon(
          onPressed: bench.create,
          icon: const Icon(Icons.add, size: 18),
          label: Text(t('New import', 'Nouvel import')),
        ),
      ],
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('Status', 'Statut'),
          value: bench.filterOrNull('state'),
          options: {for (final key in importStates) key: importState(key, t)},
          onChanged: (value) => bench.setFilter({'state': value}),
        ),
        FilterChip(
          label: Text(t('Only mine', 'Les miens')),
          selected: bench.filter('by') == 'me',
          onSelected: (on) => bench.setFilter({'by': on ? 'me' : null}),
        ),
      ],
      columns: [
        Col(
          label: t('Started', 'Commencé'),
          flex: 3,
          cell: (_, row) => TwoLine(
            lang.dateTime(schoolTime(work, row.opt('createdAt'))),
            service.owns(row) ? t('By you', 'Par vous') : t('By a colleague', 'Par un collègue'),
          ),
        ),
        Col(
          label: t('School year', 'Année scolaire'),
          width: 150,
          from: 620,
          cell: (_, row) => Cell(service.years[row['academicYearId']] ?? '—'),
        ),
        Col(
          label: t('Status', 'Statut'),
          width: 140,
          cell: (_, row) =>
              StatusPill(importState(row.s('state'), t), tone: importTone(row.s('state'))),
        ),
      ],
      panel: (context, bench, id, row) {
        if (id == null) {
          return switch (bench.action) {
            'new' => service.years.isEmpty ? _noYear(context, bench) : _Start(bench, service),
            'templates' => Inspector(
              title: t('Templates', 'Modèles'),
              onClose: bench.endAction,
              child: KindList(service: service, yearId: work.yearId),
            ),
            _ => null,
          };
        }
        return LScopedView<ImportDesk>.put(
          () => ImportDesk(context.session, id),
          key: ValueKey(id),
          builder: (context, desk) => _ImportPanel(bench, desk),
        );
      },
    );
  }

  static Widget _noYear(BuildContext context, Bench bench) => Inspector(
    title: context.t('New import', 'Nouvel import'),
    onClose: bench.endAction,
    child: Notice(
      context.t(
        'Create a school year before importing.',
        'Créez une année scolaire avant d’importer.',
      ),
      tone: Tone.warn,
    ),
  );
}

List<FormItem> _settings(BuildContext context, ImportService service, Json? batch) {
  final t = context.t;
  return [
    if (batch == null)
      ChoiceItem(
        'year',
        t('School year', 'Année scolaire'),
        initial: context.work.yearId ?? service.years.keys.first,
        options: service.years,
      ),
    ChoiceItem(
      'mode',
      t('Records the school already has', 'Fiches déjà présentes à l’école'),
      initial: batch?.opt('defaultOnExisting') ?? 'M',
      options: {
        for (final key in const ['M', 'S', 'O']) key: modeName(key, t),
      },
      help: t(
        'The on_existing column of a file can say otherwise for one row.',
        'La colonne on_existing d’un fichier permet un autre choix pour une ligne.',
      ),
    ),
    ViewItem(
      (context, values) => Notice(
        modeHelp(values.s('mode'), t),
        tone: values.s('mode') == 'O' ? Tone.warn : Tone.neutral,
      ),
    ),
    DateItem(
      'date',
      t('Enrolment date', 'Date d’inscription'),
      initial: batch?.day('enrollmentEffectiveDate') ?? '',
      required: false,
      help: t(
        'Used for new students when the file gives no date.',
        'Utilisée pour les nouveaux élèves quand le fichier ne donne pas de date.',
      ),
    ),
  ];
}

Json _sent(FormValues values) => {
  'defaultOnExisting': values.s('mode'),
  'enrollmentEffectiveDate': values.opt('date'),
};

class _Start extends StatefulWidget {
  const _Start(this.bench, this.service);
  final Bench bench;
  final ImportService service;

  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> {
  String? _saved;

  /// The imports there were before the first attempt. When an answer is lost,
  /// the one created since is opened instead of making a second.
  Set<String>? _known;

  Future<void> _create(FormValues values) async {
    final service = widget.service;
    final session = context.session;
    final settings = {..._sent(values), 'academicYearId': values.s('year')};
    final history = await service.history();
    final known = _known ??= {for (final row in history) row.id};
    final made = history
        .where(
          (row) =>
              !known.contains(row.id) &&
              service.owns(row) &&
              row['academicYearId'] == settings['academicYearId'] &&
              row['defaultOnExisting'] == settings['defaultOnExisting'],
        )
        .firstOrNull;
    _saved = (made ?? await service.create(settings)).id;
    session.touch(const ['imports']);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return FormPanel.on(
      widget.bench,
      title: t('New import', 'Nouvel import'),
      submit: t('Continue to the files', 'Continuer vers les fichiers'),
      items: _settings(context, widget.service, null),
      onSubmit: _create,
      onDone: () => widget.bench.openId(_saved!),
    );
  }
}

class _ImportPanel extends StatelessWidget {
  const _ImportPanel(this.bench, this.desk);
  final Bench bench;
  final ImportDesk desk;

  Future<void> _run(BuildContext context) async {
    final t = context.t;
    final detail = desk.detail!;
    final n = detail.ready;
    final left = detail.lines.length - n;
    final mode = detail.batch.s('defaultOnExisting');
    final sure = await confirm(
      context,
      title: n == 1
          ? t('Import 1 row?', 'Importer 1 ligne ?')
          : t('Import $n rows?', 'Importer $n lignes ?'),
      detail: [
        '${t('Records the school already has:', 'Fiches déjà présentes :')} ${modeName(mode, t).toLowerCase()}. ${modeHelp(mode, t)}',
        if (left > 0)
          left == 1
              ? t('1 other row is left out.', '1 autre ligne est laissée de côté.')
              : t('$left other rows are left out.', '$left autres lignes sont laissées de côté.'),
        t('There is no undo button once it is done.', 'L’import ne s’annule pas une fois terminé.'),
      ].join('\n\n'),
      action: t('Import', 'Importer'),
      danger: mode == 'O',
    );
    if (!sure || !context.mounted) return;
    await runNow(context, () => desk.change('confirm'), done: t('Import started', 'Import lancé'));
  }

  Future<void> _stop(BuildContext context) async {
    final t = context.t;
    final sure = await confirm(
      context,
      title: t('Stop this import?', 'Arrêter cet import ?'),
      detail: t(
        'The rows already saved stay. The others are not imported.',
        'Les lignes déjà enregistrées restent. Les autres ne sont pas importées.',
      ),
      action: t('Stop', 'Arrêter'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    await runNow(context, () => desk.change('cancel'), done: t('Import stopped', 'Import arrêté'));
  }

  Future<void> _check(BuildContext context, {bool again = false}) async {
    final t = context.t;
    final done = await runNow(
      context,
      () => desk.change(again ? 'retry' : 'validate'),
      done: t('Files checked', 'Fichiers vérifiés'),
    );
    if (done && desk.detail!.lines.length > desk.detail!.ready) bench.show('rows');
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final detail = desk.detail;
    if (detail == null) {
      if (desk.failure case final error?) return ReadFailure(bench, error, desk.load);
      return Inspector(title: '', onClose: bench.close, child: const LoadingState());
    }
    final batch = detail.batch;
    if (desk.editable && bench.action == 'edit') {
      return FormPanel.on(
        bench,
        title: t('Import settings', 'Réglages de l’import'),
        submit: t('Save', 'Enregistrer'),
        done: t(
          'Settings saved. Check the files again.',
          'Réglages enregistrés. Vérifiez de nouveau les fichiers.',
        ),
        allowUnchanged: false,
        items: _settings(context, desk.service, batch),
        onSubmit: (values) => desk.change('settings', _sent(values)),
      );
    }
    if (desk.editable && bench.action == 'file') {
      return Inspector(
        title: t('Add files', 'Ajouter des fichiers'),
        onClose: bench.endAction,
        actions: [
          FilledButton(
            onPressed: desk.sending == null ? bench.endAction : null,
            child: Text(t('Done', 'Terminé')),
          ),
        ],
        child: KindList(service: desk.service, yearId: batch.s('academicYearId'), desk: desk),
      );
    }
    final files = detail.files.isNotEmpty;
    final idle = desk.busy == null && desk.sending == null;
    final failed = detail.state == 'completed' && detail.counts.i('failed') > 0;
    final tab = bench.tab == 'rows' && files ? 'rows' : '';
    return Inspector(
      title: t(
        'Import of ${lang.dateTime(schoolTime(work, batch.opt('createdAt')))}',
        'Import du ${lang.dateTime(schoolTime(work, batch.opt('createdAt')))}',
      ),
      subtitle: Text(desk.service.years[batch['academicYearId']] ?? ''),
      status: [StatusPill(importState(detail.state, t), tone: importTone(detail.state))],
      onClose: bench.close,
      trailing: [
        IconButton(
          tooltip: t('Refresh', 'Actualiser'),
          onPressed: idle ? desk.load : null,
          icon: const Icon(Icons.refresh),
        ),
      ],
      actions: [
        if (detail.running && desk.owner)
          OutlinedButton(
            onPressed: idle ? () => _stop(context) : null,
            child: Text(t('Stop', 'Arrêter')),
          ),
        if (desk.editable) ...[
          if (detail.approval != null)
            AsyncButton(
              label: detail.ready == 1
                  ? t('Import 1 row', 'Importer 1 ligne')
                  : t('Import ${detail.ready} rows', 'Importer ${detail.ready} lignes'),
              primary: true,
              onPressed: idle && desk.mayRun ? () => _run(context) : null,
            )
          else if (files && !failed)
            AsyncButton(
              label: detail.state == 'draft'
                  ? t('Check the files', 'Vérifier les fichiers')
                  : t('Check again', 'Vérifier de nouveau'),
              primary: detail.state == 'draft',
              onPressed: idle ? () => _check(context) : null,
            ),
          if (failed)
            AsyncButton(
              label: t('Check the failed rows again', 'Revérifier les lignes en échec'),
              primary: true,
              onPressed: idle ? () => _check(context, again: true) : null,
            ),
          (files ? OutlinedButton.new : FilledButton.new)(
            onPressed: idle ? () => bench.act('file') : null,
            child: Text(t('Add files', 'Ajouter des fichiers')),
          ),
          if (detail.approval != null)
            AsyncButton(
              label: t('Check again', 'Vérifier de nouveau'),
              onPressed: idle ? () => _check(context) : null,
            ),
          TextButton(
            onPressed: idle ? () => bench.act('edit') : null,
            child: Text(t('Settings', 'Réglages')),
          ),
        ],
      ],
      tabs: !files
          ? null
          : TabStrip(
              value: tab,
              tabs: {
                '': t('Overview', 'Vue d’ensemble'),
                'rows': t(
                  'Rows (${lang.number(detail.lines.length)})',
                  'Lignes (${lang.number(detail.lines.length)})',
                ),
              },
              onChanged: bench.show,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (desk.failure case final error?)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                describeRead(error, t),
                tone: Tone.warn,
                action: TextButton(onPressed: desk.load, child: Text(t('Try again', 'Réessayer'))),
              ),
            ),
          if (tab == 'rows') ImportRows(desk) else _Overview(bench, desk),
        ],
      ),
    );
  });
}

class _Overview extends StatelessWidget {
  const _Overview(this.bench, this.desk);
  final Bench bench;
  final ImportDesk desk;

  String _next(BuildContext context) {
    final t = context.t;
    final detail = desk.detail!;
    final ready = detail.ready;
    final wrong = detail.lines.length - ready;
    return switch (detail.state) {
      'draft' when detail.files.isEmpty => t(
        'Download a template, fill it in, then add it here. You can add several files: students first, then their guardians and bills.',
        'Téléchargez un modèle, remplissez-le, puis ajoutez-le ici. Vous pouvez ajouter plusieurs fichiers : d’abord les élèves, puis leurs responsables et leurs factures.',
      ),
      'draft' => t(
        'Check the files next. Nothing changes in the school until you import.',
        'Vérifiez maintenant les fichiers. Rien ne change dans l’école avant l’import.',
      ),
      'validated' when ready == 0 => t(
        'No row is ready. Look at the rows, correct the file, then replace it.',
        'Aucune ligne n’est prête. Consultez les lignes, corrigez le fichier, puis remplacez-le.',
      ),
      'validated' when wrong > 0 => t(
        'You can import the ready rows now. For the others, download the corrections, fix them and replace the file.',
        'Vous pouvez importer dès maintenant les lignes prêtes. Pour les autres, téléchargez les corrections, modifiez-les et remplacez le fichier.',
      ),
      'validated' => t(
        'Every row is ready. Look at the changes, then import.',
        'Toutes les lignes sont prêtes. Regardez les changements, puis importez.',
      ),
      'running' => t(
        'The import goes on by itself. You can leave this page.',
        'L’import se poursuit tout seul. Vous pouvez quitter cette page.',
      ),
      'cancelled' => t(
        'This import was stopped. The rows already saved stay.',
        'Cet import a été arrêté. Les lignes déjà enregistrées restent.',
      ),
      _
          when detail.counts.i('failed') +
                  detail.counts.i('blocked') +
                  detail.counts.i('dependency_blocked') >
              0 =>
        t(
          'Some rows were not imported. Download the corrections, fix them and replace the file.',
          'Certaines lignes n’ont pas été importées. Téléchargez les corrections, modifiez-les et remplacez le fichier.',
        ),
      _ => t('The import is finished.', 'L’import est terminé.'),
    };
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final lang = context.lang;
    final detail = desk.detail!;
    final batch = detail.batch;
    final outcomes = desk.outcomes;
    final total = importOutcomes.fold(0, (sum, key) => sum + detail.counts.i(key));
    final left = detail.counts.i('pending');
    final effects = [
      for (final key in detail.counts.keys)
        if (detail.counts.i(key) > 0) ?sideEffect(key, detail.counts.i(key), t),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (detail.state != 'cancelled') ...[
          Stages(
            [
              t('Files', 'Fichiers'),
              t('Check', 'Vérification'),
              t('Import', 'Import'),
              t('Finished', 'Terminé'),
            ],
            switch (detail.state) {
              'draft' => 0,
              'validated' => 1,
              'running' => 2,
              _ => 3,
            },
          ),
          const SizedBox(height: Gap.md),
        ],
        if (!desk.owner) ...[
          Notice(
            t(
              'A colleague started this import. You can follow it, not change it.',
              'Un collègue a commencé cet import. Vous pouvez le suivre, pas le modifier.',
            ),
          ),
          const SizedBox(height: Gap.sm),
        ],
        Notice(
          _next(context),
          tone: switch (detail.state) {
            'completed' when detail.counts.i('failed') > 0 => Tone.warn,
            'completed' => Tone.ok,
            'validated' when detail.ready == 0 => Tone.warn,
            _ => Tone.info,
          },
          live: true,
        ),
        if (detail.validated && !desk.mayRun) ...[
          const SizedBox(height: Gap.sm),
          Notice(
            t(
              'Your access no longer covers some of these rows. Ask someone who manages access.',
              'Vos droits ne couvrent plus certaines de ces lignes. Adressez-vous à la personne qui gère les accès.',
            ),
            tone: Tone.danger,
          ),
        ],
        if (detail.running && total > 0) ...[
          const SizedBox(height: Gap.md),
          LinearProgressIndicator(
            value: (total - left) / total,
            backgroundColor: context.ed.fill,
            semanticsLabel: t('Rows done', 'Lignes traitées'),
          ),
          const SizedBox(height: 6),
          Text(
            t(
              '${lang.number(total - left)} of ${lang.number(total)} rows done',
              '${lang.number(total - left)} lignes traitées sur ${lang.number(total)}',
            ),
            style: context.type.bodySmall,
          ),
        ],
        if (detail.state != 'draft' && outcomes.isNotEmpty) ...[
          const SizedBox(height: Gap.md),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              for (final MapEntry(:key, :value) in outcomes.entries)
                ActionChip(
                  avatar: Icon(Icons.circle, size: 10, color: _dot(context, outcomeTone(key))),
                  label: Text('${outcomeName(key, t)} · ${lang.number(value)}'),
                  onPressed: () {
                    desk.look(outcome: key, file: '', text: '');
                    bench.show('rows');
                  },
                ),
            ],
          ),
        ],
        if (effects.isNotEmpty) ...[
          const SizedBox(height: Gap.sm),
          Text(effects.join(' · '), style: context.type.bodySmall),
        ],
        if (desk.sending case final name?) ...[
          const SizedBox(height: Gap.md),
          Text(t('Sending $name…', 'Envoi de $name…')),
        ],
        if (detail.files.isNotEmpty) SectionTitle(t('Files', 'Fichiers')),
        for (final file in detail.files.values) _File(desk, file),
        SectionTitle(t('Settings', 'Réglages')),
        Facts([
          (t('Existing records', 'Fiches existantes'), modeName(batch.s('defaultOnExisting'), t)),
          if (batch.opt('enrollmentEffectiveDate') != null)
            (
              t('Enrolment date', 'Date d’inscription'),
              lang.day(batch.opt('enrollmentEffectiveDate')),
            ),
          (
            t('Last change', 'Dernière modification'),
            lang.dateTime(schoolTime(context.work, batch.opt('updatedAt'))),
          ),
        ]),
        const SizedBox(height: Gap.md),
        CopyableId(desk.id),
      ],
    );
  });

  static Color _dot(BuildContext context, Tone tone) => switch (tone) {
    Tone.ok => context.ed.ok,
    Tone.danger => context.ed.danger,
    Tone.warn => context.ed.warn,
    Tone.info || Tone.primary => context.ed.info,
    _ => context.ed.muted,
  };
}

class _File extends StatelessWidget {
  const _File(this.desk, this.file);
  final ImportDesk desk;
  final Json file;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final id = file.s('fileId');
    final kind = ImportKind.parse(file['type'])!;
    final rows = desk.detail!.lines.where((row) => row.obj('source')['fileId'] == id).length;
    final idle = desk.busy == null && desk.sending == null;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: Row(
        children: [
          Icon(Icons.description_outlined, size: 20, color: context.ed.muted),
          const SizedBox(width: Gap.md),
          Expanded(
            child: TwoLine(
              file.s('fileName'),
              [
                kindName(kind, t),
                rows == 1 ? t('1 row', '1 ligne') : t('$rows rows', '$rows lignes'),
                if (file.i('revision') > 1)
                  t('version ${file.i('revision')}', 'version ${file.i('revision')}'),
              ].join(' · '),
            ),
          ),
          _Downloads(
            label: t('Corrections', 'Corrections'),
            options: {
              for (final format in const ['xlsx', 'csv'])
                format == 'csv' ? 'CSV' : 'Excel': () => desk.service.download('report', format, {
                  'batchId': desk.id,
                  'fileId': id,
                }, () => !desk.isClosed),
            },
          ),
          if (desk.editable && kind.allowed(context.work))
            AsyncButton(
              label: t('Replace', 'Remplacer'),
              onPressed: !idle ? null : () => sendFiles(context, desk, kind, replace: id),
            ),
        ],
      ),
    );
  });
}

/// Chooses files of one kind and sends them.
Future<void> sendFiles(
  BuildContext context,
  ImportDesk desk,
  ImportKind kind, {
  String? replace,
}) async {
  final t = context.t;
  const accept = '.csv,.xlsx';
  final files = replace == null ? await pickFiles(accept) : [?await pickFile(accept)];
  if (files.isEmpty || !context.mounted) return;
  await runNow(
    context,
    () => desk.upload(kind, files, t, replace: replace),
    done: files.length == 1
        ? t('${files.first.name} added', '${files.first.name} ajouté')
        : t('${files.length} files added', '${files.length} fichiers ajoutés'),
  );
}

/// What can be imported, in the order that lets each file build on the last,
/// with its template and what the school holds today.
class KindList extends StatelessWidget {
  const KindList({super.key, required this.service, required this.yearId, this.desk});
  final ImportService service;
  final String? yearId;

  /// The import files are added to. Without one only downloads are offered.
  final ImportDesk? desk;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final desk = this.desk;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t(
            'Excel or CSV, 5 MB at most per file. Follow this order when files build on each other.',
            'Excel ou CSV, 5 Mo maximum par fichier. Suivez cet ordre quand un fichier dépend d’un autre.',
          ),
          style: context.type.bodySmall,
        ),
        const SizedBox(height: Gap.sm),
        if (desk?.sending case final name?)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: Notice(t('Sending $name…', 'Envoi de $name…'), live: true),
          ),
        for (final kind in ImportKind.allowedFor(context.work))
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: context.ed.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TwoLine(kindName(kind, t), switch (desk?.detail?.files.values
                      .where((x) => x['type'] == kind.key)
                      .length) {
                    null || 0 => null,
                    1 => t('1 file added', '1 fichier ajouté'),
                    final int n => t('$n files added', '$n fichiers ajoutés'),
                  }),
                ),
                _Downloads(
                  label: t('Template', 'Modèle'),
                  options: {
                    for (final format in const ['xlsx', 'csv'])
                      t(
                        'Empty template (${format == 'csv' ? 'CSV' : 'Excel'})',
                        'Modèle vide (${format == 'csv' ? 'CSV' : 'Excel'})',
                      ): () =>
                          service.download('template', format, {'type': kind.key}, () => true),
                    if (yearId != null)
                      t('What the school has today (Excel)', 'Les données actuelles (Excel)'): () =>
                          service.download('export', 'xlsx', {
                            'type': kind.key,
                            'academicYearId': yearId,
                          }, () => true),
                  },
                ),
                if (desk != null)
                  AsyncButton(
                    label: t('Add', 'Ajouter'),
                    icon: Icons.upload_file_outlined,
                    onPressed: desk.sending != null || desk.busy != null
                        ? null
                        : () => sendFiles(context, desk, kind),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Downloads extends StatelessWidget {
  const _Downloads({required this.label, required this.options});
  final String label;
  final Map<String, Future<void> Function()> options;

  @override
  Widget build(BuildContext context) => Popover(
    width: 300,
    anchor: (context, toggle, _) => TextButton.icon(
      onPressed: toggle,
      icon: const Icon(Icons.download_outlined, size: 18),
      label: Text(label),
    ),
    content: (_, close) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(:key, :value) in options.entries)
          PopoverOption(
            label: key,
            onTap: () {
              close();
              runNow(context, value, done: context.t('Downloaded', 'Téléchargé'));
            },
          ),
      ],
    ),
  );
}
