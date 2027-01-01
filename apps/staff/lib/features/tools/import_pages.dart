import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/browser.dart';
import '../../core/errors.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/steps.dart';
import 'import_desk.dart';
import 'import_kind.dart';
import 'import_rows.dart';
import 'import_service.dart';
import 'import_start.dart';
import 'import_text.dart';
import 'imports.dart' show importsPath;

/// The five steps, each with the way to open it again when there is one.
List<FlowStep> importSteps(
  Translate t, {
  VoidCallback? what,
  VoidCallback? files,
  VoidCallback? check,
}) => [
  (label: t('What', 'Quoi'), onTap: what),
  (label: t('Files', 'Fichiers'), onTap: files),
  (label: t('Check', 'Vérification'), onTap: check),
  (label: t('Import', 'Import'), onTap: null),
  (label: t('Result', 'Résultat'), onTap: null),
];

IconData kindIcon(ImportKind kind) => switch (kind) {
  ImportKind.students => Icons.school_outlined,
  ImportKind.guardians => Icons.family_restroom_outlined,
  ImportKind.links => Icons.link,
  ImportKind.teachers => Icons.co_present_outlined,
  ImportKind.staff => Icons.badge_outlined,
  ImportKind.classes => Icons.meeting_room_outlined,
  ImportKind.subjects => Icons.menu_book_outlined,
  ImportKind.offerings => Icons.playlist_add_check,
  ImportKind.assignments => Icons.person_add_alt_outlined,
  ImportKind.chapters => Icons.format_list_numbered,
  ImportKind.billing => Icons.request_quote_outlined,
  ImportKind.payments => Icons.payments_outlined,
  ImportKind.disciplines => Icons.category_outlined,
  ImportKind.placements => Icons.how_to_reg_outlined,
};

String _filesOf(ImportKind kind, Translate t) => t(
  'Add your file: ${kindName(kind, t).toLowerCase()}',
  'Ajoutez votre fichier : ${kindName(kind, t).toLowerCase()}',
);

/// The files step of an import that does not exist yet.
class StartFiles extends StatelessWidget {
  const StartFiles(this.start, this.kind, {super.key});
  final ImportStart start;
  final ImportKind kind;

  Future<void> _send(BuildContext context, List<PickedFile> files) async {
    final t = context.t;
    final nav = context.nav;
    final messenger = ScaffoldMessenger.of(context);
    ({String id, List<String> failed})? made;
    final error = await context.attempt(() async => made = await start.send(kind, files, t));
    if (made case final done?) {
      nav.open('$importsPath/${done.id}');
      if (done.failed.isNotEmpty) {
        showToast(messenger, done.failed.join('\n'), tone: Tone.danger);
      }
    } else if (error != null && error.isNotEmpty) {
      showToast(messenger, error, tone: Tone.danger);
    }
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    void what() => context.nav.set({'kind': null});
    return StepPage(
      title: t('Import', 'Importer'),
      steps: importSteps(t, what: what),
      at: 1,
      question: _filesOf(kind, t),
      help: kindHint(kind, t),
      back: what,
      next: [
        FilledButton(onPressed: null, child: Text(t('Check the files', 'Vérifier les fichiers'))),
      ],
      why: t('Add a file to go on.', 'Ajoutez un fichier pour continuer.'),
      child: WithAside(
        aside: [_Template(start.service, kind)],
        child: _Main(
          files: _DropBox(
            sending: start.sending,
            enabled: start.sending == null,
            onFiles: (files) => _send(context, files),
          ),
          existing: _Existing(
            mode: start.mode,
            date: start.date,
            dated: kind == ImportKind.students,
            onChanged: start.sending != null
                ? null
                : ({mode, date}) => start.set(mode: mode, date: date),
          ),
        ),
      ),
    );
  });
}

/// An import from its first file to its result. Its state says which step it
/// is at; `step` only reopens an earlier one or looks at the next.
class ImportPage extends StatelessWidget {
  const ImportPage(this.id, {super.key, this.kind, this.step});
  final String id;

  /// What the next file is about, when it is not like the first.
  final ImportKind? kind;
  final String? step;

  @override
  Widget build(BuildContext context) => LScopedView<ImportDesk>.put(
    () => ImportDesk(context.session, id),
    key: ValueKey(id),
    builder: (context, desk) {
      final detail = desk.detail;
      if (detail == null) {
        final t = context.t;
        return Workbench(
          title: t('Import', 'Importer'),
          body: desk.failure == null
              ? const LoadingState()
              : missing(desk.failure!)
              ? EmptyState(
                  icon: Icons.search_off,
                  title: t('This import no longer exists', 'Cet import n’existe plus'),
                  action: OutlinedButton(
                    onPressed: () => context.nav.open(importsPath),
                    child: Text(t('Start an import', 'Commencer un import')),
                  ),
                )
              : FailedState(message: describeRead(desk.failure!, t), retry: desk.load),
        );
      }
      final files = detail.files.isNotEmpty;
      return switch (detail.state) {
        'running' => _Running(desk),
        _ when desk.editable && (detail.state == 'draft' || step == 'files') => _Files(desk, kind),
        'draft' => _Checked(desk),
        'validated' when step == 'import' && detail.approval != null && desk.editable => _Confirm(
          desk,
        ),
        'validated' when files => _Checked(desk),
        _ => _Finished(desk),
      };
    },
  );
}

/// What every step of one import shows around its own work.
class _Frame extends StatelessWidget {
  const _Frame(
    this.desk, {
    required this.at,
    required this.child,
    this.question,
    this.help,
    this.back,
    this.next = const [],
    this.why,
  });
  final ImportDesk desk;
  final int at;
  final Widget child;
  final String? question, help, why;
  final VoidCallback? back;
  final List<Widget> next;

  static void go(BuildContext context, ImportDesk desk, [String? step]) =>
      context.nav.open('$importsPath/${Uri.encodeComponent(desk.id)}', {'step': step});

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final lang = context.lang;
    final detail = desk.detail!;
    final idle = desk.busy == null && desk.sending == null;
    final kinds = {for (final file in detail.files.values) ?ImportKind.parse(file['type'])};
    final started = lang.dateTime(schoolTime(context.work, detail.batch.opt('createdAt')));
    return StepPage(
      title: [
        t('Import', 'Importer'),
        // Naming every kind takes the whole top of a phone.
        if (kinds.length == 1)
          kindName(kinds.single, t).toLowerCase()
        else if (kinds.length > 1)
          t('${detail.files.length} files', '${detail.files.length} fichiers'),
      ].join(' · '),
      description: [
        desk.owner
            ? t('Started on $started', 'Commencé le $started')
            : t('Started by a colleague on $started', 'Commencé par un collègue le $started'),
        ?desk.service.years[detail.batch['academicYearId']],
      ].join(' · '),
      actions: [
        IconButton(
          tooltip: t('Refresh', 'Actualiser'),
          onPressed: idle ? desk.load : null,
          icon: const Icon(Icons.refresh),
        ),
        OutlinedButton.icon(
          onPressed: () => context.nav.open(importsPath, {'view': 'history'}),
          icon: const Icon(Icons.history, size: 18),
          label: Text(t('Past imports', 'Imports passés')),
        ),
      ],
      steps: importSteps(
        t,
        what: idle ? () => context.nav.open(importsPath) : null,
        files: idle && desk.editable ? () => go(context, desk, 'files') : null,
        check: idle && detail.validated ? () => go(context, desk) : null,
      ),
      at: at,
      question: question,
      help: help,
      back: idle ? back : null,
      next: next,
      why: why,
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
          if (!desk.owner)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                t(
                  'A colleague started this import. You can follow it, not change it.',
                  'Un collègue a commencé cet import. Vous pouvez le suivre, pas le modifier.',
                ),
              ),
            ),
          child,
          const SizedBox(height: Gap.lg),
          CopyableId(desk.id),
        ],
      ),
    );
  });
}

class _Files extends StatelessWidget {
  const _Files(this.desk, this.chosen);
  final ImportDesk desk;
  final ImportKind? chosen;

  Future<void> _send(BuildContext context, ImportKind kind, List<PickedFile> files) {
    final t = context.t;
    return runNow(
      context,
      () => desk.upload(kind, files, t),
      done: files.length == 1
          ? t('${files.first.name} added', '${files.first.name} ajouté')
          : t('${files.length} files added', '${files.length} fichiers ajoutés'),
    );
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final detail = desk.detail!;
    final batch = detail.batch;
    final files = detail.files.values.toList();
    final open = ImportKind.allowedFor(context.work);
    final kind = chosen ?? files.map((f) => ImportKind.parse(f['type'])).nonNulls.lastOrNull;
    final sends = kind != null && open.contains(kind);
    final idle = desk.busy == null && desk.sending == null;
    return _Frame(
      desk,
      at: 1,
      question: files.isEmpty
          ? kind == null
                ? t('What is your file about?', 'Que contient votre fichier ?')
                : _filesOf(kind, t)
          : files.length == 1
          ? t('1 file is ready to be checked', '1 fichier est prêt à être vérifié')
          : t(
              '${files.length} files are ready to be checked',
              '${files.length} fichiers sont prêts à être vérifiés',
            ),
      help: files.isEmpty
          ? kind == null
                ? null
                : kindHint(kind, t)
          : t(
              'Check them now, or add others. Files are checked together, and nothing changes in the school yet.',
              'Vérifiez-les maintenant ou ajoutez-en d’autres. Les fichiers sont vérifiés ensemble, et rien ne change encore dans l’école.',
            ),
      back: () => context.nav.open(importsPath),
      why: files.isEmpty ? t('Add a file to go on.', 'Ajoutez un fichier pour continuer.') : null,
      next: [
        AsyncButton(
          label: t('Check the files', 'Vérifier les fichiers'),
          primary: true,
          onPressed: files.isEmpty || !idle ? null : () => checkFiles(context, desk),
        ),
      ],
      child: WithAside(
        aside: [if (kind != null) _Template(desk.service, kind)],
        child: _Main(
          files: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (files.isNotEmpty) ...[_FileRows(desk, files), const SizedBox(height: Gap.lg)],
              if (sends)
                _DropBox(
                  label: files.isEmpty
                      ? null
                      : t(
                          'Another file: ${kindName(kind, t).toLowerCase()}',
                          'Un autre fichier : ${kindName(kind, t).toLowerCase()}',
                        ),
                  sending: desk.sending,
                  enabled: idle,
                  onFiles: (picked) => _send(context, kind, picked),
                ),
              if (open.length > 1)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsets.only(top: Gap.sm),
                    child: Popover(
                      width: 300,
                      anchor: (context, toggle, _) => TextButton.icon(
                        onPressed: idle ? toggle : null,
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(
                          kind == null
                              ? t('Choose what it is about', 'Choisir son contenu')
                              : t(
                                  'Add a file about something else',
                                  'Ajouter un autre type de fichier',
                                ),
                        ),
                      ),
                      content: (_, close) => Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final other in open)
                            PopoverOption(
                              label: kindName(other, t),
                              selected: other == kind,
                              onTap: () {
                                close();
                                context.nav.set({'kind': other.key});
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          existing: _Existing(
            mode: batch.s('defaultOnExisting'),
            date: batch.day('enrollmentEffectiveDate'),
            dated: kind == ImportKind.students || files.any((f) => f['type'] == 'students'),
            onChanged: !idle
                ? null
                : ({mode, date}) {
                    // A day being typed is not sent before it is one.
                    if (date != null && date.isNotEmpty && !isDay(date)) return;
                    final day = date ?? batch.day('enrollmentEffectiveDate');
                    runNow(
                      context,
                      () => desk.change('settings', {
                        'defaultOnExisting': mode ?? batch.s('defaultOnExisting'),
                        'enrollmentEffectiveDate': day.isEmpty ? null : day,
                      }),
                      done: t('Setting saved', 'Réglage enregistré'),
                    );
                  },
          ),
        ),
      ),
    );
  });
}

/// Checks every row, then shows what was found.
Future<void> checkFiles(BuildContext context, ImportDesk desk, {bool again = false}) async {
  final t = context.t;
  final done = await runNow(
    context,
    () => desk.change(again ? 'retry' : 'validate'),
    done: t('Files checked', 'Fichiers vérifiés'),
  );
  if (done && context.mounted) _Frame.go(context, desk);
}

class _Checked extends StatelessWidget {
  const _Checked(this.desk);
  final ImportDesk desk;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final detail = desk.detail!;
    final ready = detail.ready;
    final wrong = detail.counts.i('blocked') + detail.counts.i('dependency_blocked');
    final idle = desk.busy == null && desk.sending == null;
    final checked = detail.validated;
    return _Frame(
      desk,
      at: checked ? 2 : 1,
      question: !checked
          ? t('Not checked yet', 'Pas encore vérifié')
          : wrong == 0
          ? ready == 0
                ? t('There is nothing new to import', 'Il n’y a rien de nouveau à importer')
                : _rows(ready, t, ready: true)
          : ready == 0
          ? t('No row is ready yet', 'Aucune ligne n’est prête')
          : '${_rows(ready, t, ready: true)}, ${t('$wrong to correct', '$wrong à corriger')}',
      help: !checked
          ? null
          : wrong > 0
          ? t(
              'Correct the others in your file and replace it, or import the ready ones now and leave the others out.',
              'Corrigez les autres dans votre fichier puis remplacez-le, ou importez dès maintenant celles qui sont prêtes.',
            )
          : ready == 0
          ? t('The school already has all of it.', 'L’école possède déjà toutes ces informations.')
          : t(
              'Open a row to see what changes. Nothing is saved until the next step.',
              'Ouvrez une ligne pour voir ce qui change. Rien n’est enregistré avant l’étape suivante.',
            ),
      back: desk.editable ? () => _Frame.go(context, desk, 'files') : null,
      why: checked && ready > 0 && !desk.mayRun
          ? t(
              'Your access does not cover some of these rows.',
              'Vos droits ne couvrent pas certaines de ces lignes.',
            )
          : null,
      next: [
        if (desk.editable && wrong > 0)
          AsyncButton(
            label: t('Check again', 'Vérifier de nouveau'),
            onPressed: idle ? () => checkFiles(context, desk) : null,
          ),
        if (desk.editable && checked)
          FilledButton(
            onPressed: idle && detail.approval != null && desk.mayRun
                ? () => _Frame.go(context, desk, 'import')
                : null,
            child: Text(
              ready == 0
                  ? t('Import', 'Importer')
                  : t('Continue with $ready', 'Continuer avec $ready'),
            ),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (checked && desk.alike.length > 1) ...[
            Notice(
              t(
                '${desk.alike.length} rows look like records the school already has.',
                '${desk.alike.length} lignes ressemblent à des fiches que l’école a déjà.',
              ),
              tone: Tone.info,
              action: AsyncButton(
                label: t('Update the records found', 'Modifier les fiches trouvées'),
                onPressed: !idle
                    ? null
                    : () => runNow(context, () async {
                        final left = await desk.useFound();
                        if (left > 0) {
                          throw Refusal(
                            left == 1
                                ? t(
                                    'One row still needs you to choose its record.',
                                    'Il reste une ligne dont la fiche est à choisir.',
                                  )
                                : t(
                                    '$left rows still need you to choose their record.',
                                    'Il reste $left lignes dont la fiche est à choisir.',
                                  ),
                          );
                        }
                      }, done: t('Choices saved', 'Choix enregistrés')),
              ),
            ),
            const SizedBox(height: Gap.lg),
          ],
          if (wrong > 0) ...[_FileCard(desk, corrects: true), const SizedBox(height: Gap.lg)],
          ImportRows(desk),
        ],
      ),
    );
  });
}

String _rows(int n, Translate t, {bool ready = false}) => n == 1
    ? t(ready ? '1 row is ready' : '1 row', ready ? '1 ligne est prête' : '1 ligne')
    : t(ready ? '$n rows are ready' : '$n rows', ready ? '$n lignes sont prêtes' : '$n lignes');

/// The last look before anything is written.
class _Confirm extends StatelessWidget {
  const _Confirm(this.desk);
  final ImportDesk desk;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final lang = context.lang;
    final detail = desk.detail!;
    final n = detail.ready;
    final left = detail.lines.length - n;
    final mode = detail.batch.s('defaultOnExisting');
    final idle = desk.busy == null && desk.sending == null;
    return _Frame(
      desk,
      at: 3,
      question: n == 1
          ? t('Import 1 row?', 'Importer 1 ligne ?')
          : t('Import $n rows?', 'Importer $n lignes ?'),
      help: t(
        'An import cannot be undone once it has run.',
        'Un import ne s’annule pas une fois terminé.',
      ),
      back: () => _Frame.go(context, desk),
      next: [
        AsyncButton(
          label: n == 1
              ? t('Import 1 row', 'Importer 1 ligne')
              : t('Import $n rows', 'Importer $n lignes'),
          primary: true,
          onPressed: idle && desk.mayRun
              ? () async {
                  final done = await runNow(
                    context,
                    () => desk.change('confirm'),
                    done: t('Import started', 'Import lancé'),
                  );
                  if (done && context.mounted) _Frame.go(context, desk);
                }
              : null,
        ),
      ],
      child: Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Facts([
              (
                t('Files', 'Fichiers'),
                [for (final file in detail.files.values) file.s('fileName')].join(', '),
              ),
              (t('Rows to import', 'Lignes à importer'), lang.number(n)),
              if (left > 0) (t('Left out', 'Laissées de côté'), lang.number(left)),
              (t('Records already here', 'Fiches déjà présentes'), modeName(mode, t)),
              if (detail.batch.opt('enrollmentEffectiveDate') != null)
                (
                  t('Enrolment date', 'Date d’inscription'),
                  lang.day(detail.batch.opt('enrollmentEffectiveDate')),
                ),
            ]),
            const SizedBox(height: Gap.md),
            Notice(modeHelp(mode, t), tone: mode == 'O' ? Tone.warn : Tone.neutral),
          ],
        ),
      ),
    );
  });
}

class _Running extends StatelessWidget {
  const _Running(this.desk);
  final ImportDesk desk;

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

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final lang = context.lang;
    final counts = desk.detail!.counts;
    final total = importOutcomes.fold(0, (sum, key) => sum + counts.i(key));
    final done = total - counts.i('pending');
    return _Frame(
      desk,
      at: 3,
      question: t('The import is running', 'L’import est en cours'),
      help: t(
        'It goes on by itself. You can leave this page and come back.',
        'Il se poursuit tout seul. Vous pouvez quitter cette page et y revenir.',
      ),
      next: [
        if (desk.owner)
          OutlinedButton(
            onPressed: desk.busy == null ? () => _stop(context) : null,
            child: Text(t('Stop', 'Arrêter')),
          ),
      ],
      child: total == 0
          ? const LinearProgressIndicator()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LinearProgressIndicator(
                  value: done / total,
                  backgroundColor: context.ed.fill,
                  semanticsLabel: t('Rows done', 'Lignes traitées'),
                ),
                const SizedBox(height: Gap.sm),
                Text(
                  t(
                    '${lang.number(done)} of ${lang.number(total)} rows done',
                    '${lang.number(done)} lignes traitées sur ${lang.number(total)}',
                  ),
                  style: context.type.bodySmall,
                ),
              ],
            ),
    );
  });
}

class _Finished extends StatelessWidget {
  const _Finished(this.desk);
  final ImportDesk desk;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final detail = desk.detail!;
    final counts = detail.counts;
    final failed = counts.i('failed');
    final missed = failed + counts.i('blocked') + counts.i('dependency_blocked');
    final saved = counts.i('created') + counts.i('updated');
    final stopped = detail.state == 'cancelled';
    final idle = desk.busy == null && desk.sending == null;
    final effects = [
      for (final key in counts.keys)
        if (counts.i(key) > 0) ?sideEffect(key, counts.i(key), t),
    ];
    return _Frame(
      desk,
      at: 4,
      question: stopped
          ? t('This import was stopped', 'Cet import a été arrêté')
          : saved == 1
          ? t('1 record was saved', '1 fiche a été enregistrée')
          : saved == 0
          ? t('Nothing was changed', 'Rien n’a été modifié')
          : t('$saved records were saved', '$saved fiches ont été enregistrées'),
      help: stopped
          ? t('The rows already saved stay.', 'Les lignes déjà enregistrées restent.')
          : missed > 0
          ? t(
              'Some rows were not imported. Download the corrections, fix them and replace the file.',
              'Certaines lignes n’ont pas été importées. Téléchargez les corrections, modifiez-les et remplacez le fichier.',
            )
          : effects.isEmpty
          ? null
          : effects.join(' · '),
      next: [
        if (failed > 0 && desk.editable)
          AsyncButton(
            label: t('Check the failed rows again', 'Revérifier les lignes en échec'),
            primary: true,
            onPressed: idle ? () => checkFiles(context, desk, again: true) : null,
          ),
        (failed > 0 ? OutlinedButton.new : FilledButton.new)(
          onPressed: () => context.nav.open(importsPath),
          child: Text(t('Import something else', 'Importer autre chose')),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (missed > 0 && effects.isNotEmpty) ...[
            Text(effects.join(' · '), style: context.type.bodySmall),
            const SizedBox(height: Gap.md),
          ],
          if (detail.files.isNotEmpty) ...[
            _FileCard(desk, corrects: missed > 0),
            const SizedBox(height: Gap.lg),
            ImportRows(desk),
          ],
        ],
      ),
    );
  });
}

// ------------------------------------------------------------------- pieces

/// Where files are dropped or chosen.
class _DropBox extends StatefulWidget {
  const _DropBox({required this.onFiles, required this.sending, required this.enabled, this.label});
  final Future<void> Function(List<PickedFile> files) onFiles;
  final String? sending, label;
  final bool enabled;

  @override
  State<_DropBox> createState() => _DropBoxState();
}

class _DropBoxState extends State<_DropBox> with LevitStateMixin {
  late final _over = own(false.lx);
  late final void Function() _end;

  @override
  void initState() {
    super.initState();
    _end = takeDrops((over) => _over.value = over && widget.enabled, (files) {
      if (mounted && widget.enabled) widget.onFiles(files);
    });
  }

  @override
  void dispose() {
    _end();
    super.dispose();
  }

  Future<void> _choose() async {
    final files = await pickFiles('.csv,.xlsx');
    if (files.isNotEmpty && mounted) await widget.onFiles(files);
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final c = context.ed;
    final sending = widget.sending;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Gap.xl, horizontal: Gap.lg),
      decoration: BoxDecoration(
        color: _over() ? c.primary.withValues(alpha: .08) : c.wash,
        borderRadius: BorderRadius.circular(Corner.surface),
        border: Border.all(color: _over() ? c.primary : c.outline, width: _over() ? 2 : 1),
      ),
      child: sending != null
          ? Semantics(
              liveRegion: true,
              child: Column(
                children: [
                  const Loader(),
                  const SizedBox(height: Gap.md),
                  Text(t('Sending $sending…', 'Envoi de $sending…')),
                ],
              ),
            )
          : Column(
              children: [
                Icon(Icons.upload_file_outlined, size: 32, color: c.primary),
                const SizedBox(height: Gap.sm),
                Text(
                  widget.label ?? t('Drop your file here', 'Déposez votre fichier ici'),
                  style: context.type.titleSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 2),
                Text(
                  t(
                    'Excel or CSV, 5 MB at most, one sheet per file',
                    'Excel ou CSV, 5 Mo maximum, une seule feuille par fichier',
                  ),
                  style: context.type.bodySmall,
                  textAlign: TextAlign.center,
                ),
                Text(
                  t(
                    'Add all your files at once if their names say what they hold, like students.xlsx',
                    'Ajoutez tous vos fichiers à la fois si leur nom dit ce qu’ils contiennent, comme eleves.xlsx',
                  ),
                  style: context.type.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Gap.md),
                FilledButton.tonal(
                  onPressed: widget.enabled ? _choose : null,
                  child: Text(t('Choose files', 'Choisir des fichiers')),
                ),
              ],
            ),
    );
  });
}

/// The model to fill in, and what the school holds today in the same shape.
class _Template extends StatelessWidget {
  const _Template(this.service, this.kind);
  final ImportService service;
  final ImportKind kind;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    Widget get(IconData icon, String label, String endpoint, String format, Json data) => Align(
      alignment: AlignmentDirectional.centerStart,
      child: AsyncButton(
        icon: icon,
        label: label,
        onPressed: () => runNow(
          context,
          () => service.download(endpoint, format, data, () => true),
          done: t('Downloaded', 'Téléchargé'),
        ),
      ),
    );
    return TitledCard(
      title: t('No file yet?', 'Pas encore de fichier ?'),
      note: t(
        'Fill in this template and keep its column names.',
        'Remplissez ce modèle en gardant le nom des colonnes.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.sm,
        children: [
          const SizedBox.shrink(),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              for (final (format, label) in [('xlsx', 'Excel'), ('csv', 'CSV')])
                get(
                  Icons.download_outlined,
                  t('$label template', 'Modèle $label'),
                  'template',
                  format,
                  {'type': kind.key},
                ),
            ],
          ),
          if (context.work.yearId case final year?)
            get(
              Icons.table_view_outlined,
              t('What the school has today', 'Les données actuelles'),
              'export',
              'xlsx',
              {'type': kind.key, 'academicYearId': year},
            ),
        ],
      ),
    );
  }
}

/// What happens to records the school already has.
class _Existing extends StatelessWidget {
  const _Existing({
    required this.mode,
    required this.date,
    required this.dated,
    required this.onChanged,
  });
  final String mode, date;

  /// The files may enrol students, which needs a day.
  final bool dated;
  final void Function({String? mode, String? date})? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final change = onChanged;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            t('Records already here', 'Fiches déjà présentes'),
            style: context.type.titleSmall,
          ),
        ),
        const SizedBox(height: Gap.xs),
        ChoiceRows<String>(
          value: mode,
          options: {
            for (final key in const ['M', 'S', 'O']) key: (modeName(key, t), modeHelp(key, t)),
          },
          onChanged: change == null ? null : (value) => change(mode: value),
        ),
        if (dated) ...[
          const SizedBox(height: Gap.md),
          Text(
            t('Enrolment date (optional)', 'Date d’inscription (facultatif)'),
            style: context.type.labelLarge,
          ),
          const SizedBox(height: 6),
          DateField(
            value: date,
            enabled: change != null,
            onChanged: (value) => change?.call(date: value),
          ),
          const SizedBox(height: 6),
          Text(
            t(
              'For new students whose row gives no date.',
              'Pour les nouveaux élèves dont la ligne n’indique pas de date.',
            ),
            style: context.type.bodySmall,
          ),
        ],
      ],
    );
  }
}

/// The files of this import, each with its corrections and its replacement.
class _FileCard extends StatelessWidget {
  const _FileCard(this.desk, {this.corrects = false});
  final ImportDesk desk;

  /// Rows are to be corrected, so the way to do it comes first.
  final bool corrects;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final files = [
      for (final file in desk.detail!.files.values)
        if (!corrects || desk.wrongIn(file.s('fileId')) > 0) file,
    ];
    if (files.length > 2) {
      final n = files.length;
      return Surface(
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
        child: ExpansionTile(
          key: PageStorageKey('files ${desk.id}'),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: Gap.md),
          shape: const Border(),
          title: Text(
            corrects
                ? t('Correct $n files and send them again', 'Corriger et renvoyer $n fichiers')
                : t('$n files', '$n fichiers'),
            style: context.type.titleSmall,
          ),
          children: [_FileRows(desk, files, corrects: corrects)],
        ),
      );
    }
    return TitledCard(
      title: corrects
          ? t('Correct and send again', 'Corriger et renvoyer')
          : t('Files', 'Fichiers'),
      note: corrects
          ? t(
              'The corrections file holds only the rows to fix, each with its problem.',
              'Le fichier de corrections contient les lignes à revoir, avec leur problème.',
            )
          : null,
      child: _FileRows(desk, files, corrects: corrects),
    );
  });
}

class _FileRows extends StatelessWidget {
  const _FileRows(this.desk, this.files, {this.corrects = false});
  final ImportDesk desk;
  final List<Json> files;
  final bool corrects;

  @override
  Widget build(BuildContext context) => Ruled(gap: 2, [
    for (final file in files) _File(desk, file, corrects: corrects, key: ValueKey(file['fileId'])),
  ]);
}

/// The one card of this step: the files, then what they do to the records the
/// school already has.
class _Main extends StatelessWidget {
  const _Main({required this.files, required this.existing});
  final Widget files, existing;

  @override
  Widget build(BuildContext context) => Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        files,
        const SizedBox(height: Gap.lg),
        Divider(height: 1, color: context.ed.line),
        const SizedBox(height: Gap.lg),
        existing,
      ],
    ),
  );
}

class _File extends StatelessWidget {
  const _File(this.desk, this.file, {super.key, required this.corrects});
  final ImportDesk desk;
  final Json file;
  final bool corrects;

  Future<void> _replace(BuildContext context, ImportKind kind) async {
    final t = context.t;
    final picked = await pickFile('.csv,.xlsx');
    if (picked == null || !context.mounted) return;
    final done = await runNow(
      context,
      () => desk.upload(kind, [picked], t, replace: file.s('fileId')),
      done: t('${picked.name} added', '${picked.name} ajouté'),
    );
    if (done && context.mounted) _Frame.go(context, desk, 'files');
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final id = file.s('fileId');
    final kind = ImportKind.parse(file['type'])!;
    final rows = desk.detail!.lines.where((row) => row.obj('source')['fileId'] == id).length;
    final idle = desk.busy == null && desk.sending == null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Gap.md,
        runSpacing: 6,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.description_outlined, size: 20, color: context.ed.muted),
              const SizedBox(width: Gap.md),
              Flexible(
                child: TwoLine(
                  file.s('fileName'),
                  [
                    kindName(kind, t),
                    _rows(rows, t),
                    if (file.i('revision') > 1)
                      t('version ${file.i('revision')}', 'version ${file.i('revision')}'),
                  ].join(' · '),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: Gap.sm,
            children: [
              if (desk.detail!.state != 'draft')
                for (final (format, label) in [('xlsx', 'Excel'), ('csv', 'CSV')])
                  if (corrects || format == 'xlsx')
                    AsyncButton(
                      icon: Icons.download_outlined,
                      label: corrects
                          ? t('Corrections ($label)', 'Corrections ($label)')
                          : t('Report', 'Rapport'),
                      onPressed: () => runNow(
                        context,
                        () => desk.service.download('report', format, {
                          'batchId': desk.id,
                          'fileId': id,
                        }, () => !desk.isClosed),
                        done: t('Downloaded', 'Téléchargé'),
                      ),
                    ),
              if (desk.editable && kind.allowed(context.work))
                AsyncButton(
                  label: t('Replace', 'Remplacer'),
                  onPressed: idle ? () => _replace(context, kind) : null,
                ),
            ],
          ),
        ],
      ),
    );
  });
}
