import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/places.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'grade_scale.dart';
import 'levels.dart' show policyOf;
import 'reference_lists.dart';

const _touches = ['grade-scales'];

/// How marks turn into words: from 0 to 20, 16 and above is "Very good".
class ScalesPage extends StatelessWidget {
  const ScalesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final manages = holds(work, 'GRADE_SCALE_CONFIGURE');
    return ListBench(
      base: '/configuration/grade-scales',
      title: t('Grading scales', 'Barèmes'),
      panelWidth: 560,
      topics: _touches,
      search: t('Name or description', 'Nom ou description'),
      load: (query) async => ListPage.all(
        await work.client.gradeScales.listAll({'schoolId': work.schoolId}),
        query,
        search: (row) => [
          row['name'],
          row['description'],
          for (final r in row.list('ranges')) ...[r['letter'], r['interpretation']],
        ],
      ),
      labelOf: (row) => row.s('name'),
      emptyTitle: t('No grading scale yet', 'Aucun barème pour le moment'),
      emptyIcon: Icons.rule_outlined,
      actions: (context, bench, _) => [
        if (manages)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('New scale', 'Nouveau barème')),
          ),
      ],
      columns: [
        Col(
          label: t('Scale', 'Barème'),
          flex: 4,
          cell: (_, row) => TwoLine(row.s('name'), row.opt('description')),
        ),
        Col(
          label: t('Marks', 'Notes'),
          width: 110,
          cell: (_, row) => Cell(
            t(
              '${lang.number(row.n('minScore') ?? 0)} to ${lang.number(row.n('maxScore') ?? 0)}',
              '${lang.number(row.n('minScore') ?? 0)} à ${lang.number(row.n('maxScore') ?? 0)}',
            ),
          ),
        ),
        Col(
          label: t('Ranges', 'Intervalles'),
          width: 100,
          end: true,
          from: 480,
          cell: (_, row) => Cell('${row.list('ranges').length}'),
        ),
        Col(
          label: '',
          width: 130,
          from: 560,
          cell: (_, row) => row.on('isDefault')
              ? StatusPill(t('Default', 'Par défaut'), tone: Tone.info)
              : const SizedBox.shrink(),
        ),
      ],
      csvName: 'grade-scales',
      csv: [
        (t('Scale', 'Barème'), (r) => r['name']),
        (t('Lowest', 'Minimum'), (r) => r['minScore']),
        (t('Highest', 'Maximum'), (r) => r['maxScore']),
        (t('Ranges', 'Intervalles'), (r) => r.list('ranges').length),
        (t('Default', 'Par défaut'), (r) => r.on('isDefault')),
      ],
      panel: (context, bench, id, row) {
        if (id == null) {
          return bench.action == 'new' && manages ? _form(context, bench, null) : null;
        }
        if (row == null) return MissingRecord(bench);
        final scale = GradeScale(row);
        return switch (bench.action) {
              'edit' when manages => _form(context, bench, scale),
              'range' when manages && scale.continuous => _rangeForm(context, bench, scale),
              _ => null,
            } ??
            _Scale(bench, scale, manages);
      },
    );
  }

  Widget _form(BuildContext context, Bench bench, GradeScale? scale) {
    final t = context.t;
    final session = context.session;
    // The first range starts at the lowest mark, so both move together or not
    // at all.
    final anchored = scale?.intervals.isNotEmpty ?? false;
    String? number(String text) =>
        score(text) == null ? t('Enter a number.', 'Saisissez un nombre.') : null;
    return FormPanel.on(
      bench,
      title: scale?.name ?? t('New grading scale', 'Nouveau barème'),
      submit: scale == null ? t('Create', 'Créer') : t('Save', 'Enregistrer'),
      done: t('Saved.', 'Enregistré.'),
      allowUnchanged: scale == null,
      items: [
        TextItem('name', t('Name', 'Nom'), initial: scale?.name ?? '', max: 100),
        TextItem(
          'shortName',
          t('Short name', 'Nom court'),
          initial: scale?.shortName ?? '',
          required: false,
          max: 32,
        ),
        PairItem(
          TextItem(
            'min',
            t('Lowest mark', 'Note la plus basse'),
            initial: scoreText(scale?.minimum ?? 0),
            readOnly: anchored,
            check: number,
          ),
          TextItem(
            'max',
            t('Highest mark', 'Note la plus haute'),
            initial: scoreText(scale?.maximum ?? 20),
            check: number,
          ),
        ),
        ChoiceItem(
          'precision',
          t('Decimals', 'Décimales'),
          initial: scale?.precision ?? 2,
          options: {0: t('None', 'Aucune'), 1: '0,1', 2: '0,01', 3: '0,001'},
        ),
        ChoiceItem(
          'rounding',
          t('Extra decimals are', 'Les décimales en trop sont'),
          initial: scale?.truncate ?? false ? 'truncate' : 'nearest',
          options: {'nearest': t('Rounded', 'Arrondies'), 'truncate': t('Cut off', 'Coupées')},
        ),
        TextItem(
          'description',
          t('Description', 'Description'),
          initial: scale?.description ?? '',
          required: false,
          lines: 2,
        ),
      ],
      onSubmit: (values) async {
        final low = score(values.s('min'))!, high = score(values.s('max'))!;
        if (!validBounds(low, high, values.i('precision'))) {
          throw Refusal(
            t(
              'The highest mark must be above the lowest, with no more decimals than allowed.',
              'La note la plus haute doit dépasser la plus basse, sans décimale en trop.',
            ),
          );
        }
        if (scale?.intervals.any((r) => r.minimum >= high) ?? false) {
          throw Refusal(
            t(
              'Some ranges start above this highest mark. Change them first.',
              'Des intervalles commencent au-dessus de cette note. Modifiez-les d’abord.',
            ),
          );
        }
        final id = scale?.id ?? values.s(PanelForm.identity);
        await session.run('configure-grade-scale', {
          'id': id,
          'expectedRevision': scale?.revision ?? 0,
          'action': 'metadata',
          'metadata': {
            'name': values.s('name'),
            'shortName': values.opt('shortName') ?? shorten(values.s('name')),
            'description': values.opt('description'),
            'minScore': low,
            'maxScore': high,
            'decimalPlaces': values['precision'],
            'roundingMode': values['rounding'],
          },
        }, touches: _touches);
        if (scale == null) bench.opensNext(id);
      },
    );
  }

  Widget _rangeForm(BuildContext context, Bench bench, GradeScale scale) {
    final t = context.t;
    final session = context.session;
    final range = scale.intervals.where((r) => r.id == bench.subject).firstOrNull;
    final fixed = scale.anchored(range);
    return FormPanel.on(
      bench,
      title: range == null ? t('New range', 'Nouvel intervalle') : range.title,
      subtitle: Text(scale.name),
      submit: range == null ? t('Add', 'Ajouter') : t('Save', 'Enregistrer'),
      done: t('Saved.', 'Enregistré.'),
      allowUnchanged: range == null,
      items: [
        TextItem(
          'min',
          t('Starts at', 'Commence à'),
          initial: range != null
              ? scoreText(range.minimum)
              : fixed
              ? scoreText(scale.minimum)
              : '',
          readOnly: fixed,
          check: (text) =>
              score(text) == null ? t('Enter a number.', 'Saisissez un nombre.') : null,
          help: fixed
              ? t(
                  'The first range starts at the lowest mark.',
                  'Le premier intervalle commence à la note la plus basse.',
                )
              : t('It ends where the next one starts.', 'Il s’arrête où commence le suivant.'),
        ),
        TextItem(
          'letter',
          t('Code', 'Code'),
          initial: range?.letter ?? '',
          max: 20,
          hint: 'A, TB…',
        ),
        TextItem(
          'label',
          t('Meaning', 'Mention'),
          initial: range?.label ?? '',
          max: 100,
          hint: t('Very good', 'Très bien'),
        ),
      ],
      onSubmit: (values) {
        final from = score(values.s('min'))!;
        if (!scale.validInterval(range, values.s('letter'), from)) {
          throw Refusal(
            t(
              'Each range needs its own code and its own start, inside the scale.',
              'Chaque intervalle a son propre code et son propre début, dans les limites du barème.',
            ),
          );
        }
        return session.run('configure-grade-scale', {
          'id': scale.id,
          'expectedRevision': scale.revision,
          'action': 'interval',
          'interval': {
            'id': range?.id ?? values.s(PanelForm.identity),
            'letter': values.s('letter'),
            'interpretation': values.s('label'),
            'minScore': from,
          },
        }, touches: _touches);
      },
    );
  }
}

class _Scale extends StatefulWidget {
  const _Scale(this.bench, this.scale, this.manages);
  final Bench bench;
  final GradeScale scale;
  final bool manages;

  @override
  State<_Scale> createState() => _ScaleState();
}

class _ScaleState extends State<_Scale> with LevitStateMixin {
  late final _try = own(LxVar(''));

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final bench = widget.bench;
    final scale = widget.scale;
    final manages = widget.manages;
    return Inspector(
      cards: true,
      title: scale.name,
      subtitle: scale.description.isEmpty ? null : Text(scale.description),
      status: [if (scale.isDefault) StatusPill(t('Default', 'Par défaut'), tone: Tone.info)],
      onClose: bench.close,
      actions: [
        if (manages) ...[
          FilledButton.tonal(
            onPressed: () => bench.act('edit'),
            child: Text(t('Edit', 'Modifier')),
          ),
          if (scale.continuous)
            OutlinedButton(
              onPressed: () => bench.act('range'),
              child: Text(t('Add a range', 'Ajouter un intervalle')),
            ),
          if (!scale.isDefault)
            TextButton(
              onPressed: () => _command(
                context,
                title: t('Delete “${scale.name}”?', 'Supprimer « ${scale.name} » ?'),
                detail: t(
                  'A scale already used for marks is kept.',
                  'Un barème déjà utilisé pour des notes est conservé.',
                ),
                word: t('Delete', 'Supprimer'),
                body: const {'action': 'delete'},
                gone: true,
              ),
              child: Text(t('Delete', 'Supprimer')),
            ),
        ],
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            t('Marks', 'Notes'),
            children: [
              Facts([
                (
                  t('Marks', 'Notes'),
                  t(
                    'from ${lang.number(scale.minimum)} to ${lang.number(scale.maximum)}',
                    'de ${lang.number(scale.minimum)} à ${lang.number(scale.maximum)}',
                  ),
                ),
                (
                  t('Decimals', 'Décimales'),
                  '${scale.precision}, ${scale.truncate ? t('extra ones cut off', 'le reste est coupé') : t('extra ones rounded', 'le reste est arrondi')}',
                ),
              ]),
            ],
          ),
          SectionCard(
            t('Levels graded with it', 'Niveaux notés avec ce barème'),
            trailing: TextButton(
              onPressed: () => context.nav.open(Setup.levels.path),
              child: Text(t('Choose levels', 'Choisir les niveaux')),
            ),
            children: [
              Reads<List<String>>(
                key: ValueKey('levels of ${scale.id}'),
                topics: const ['levels', 'grading'],
                load: () async {
                  final work = context.work;
                  final levels = await work.client.gradeLevels.listAll({'schoolId': work.schoolId});
                  levels.sort((a, b) => a.i('order').compareTo(b.i('order')));
                  return [
                    for (final level in levels)
                      if (policyOf(level, work.yearId)?.obj('scale').id == scale.id)
                        level.s('name'),
                  ];
                },
                builder: (context, names) => Text(
                  names.isEmpty
                      ? t('No level uses it this year.', 'Aucun niveau ne l’utilise cette année.')
                      : names.join(', '),
                ),
              ),
            ],
          ),
          if (!scale.continuous) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                t(
                  'This scale comes from an earlier version, where ranges could leave gaps.',
                  'Ce barème vient d’une ancienne version, où les intervalles pouvaient laisser des trous.',
                ),
                tone: Tone.warn,
                action: !manages
                    ? null
                    : TextButton(
                        onPressed: () => _command(
                          context,
                          title: t('Convert this scale?', 'Convertir ce barème ?'),
                          detail: t(
                            'Each range will end where the next one starts. Marks between two ranges take the lower one.',
                            'Chaque intervalle s’arrêtera où commence le suivant. Une note entre deux intervalles prendra le plus bas.',
                          ),
                          word: t('Convert', 'Convertir'),
                          body: const {'action': 'convert'},
                        ),
                        child: Text(t('Convert', 'Convertir')),
                      ),
              ),
            ),
          ],
          SectionCard(
            t('What marks mean', 'Ce que valent les notes'),
            children: [
              if (scale.intervals.isEmpty)
                Text(
                  t(
                    'No range yet, so marks are shown without a word.',
                    'Aucun intervalle : les notes sont affichées sans mention.',
                  ),
                  style: context.type.bodySmall,
                ),
              Ruled(gap: 0, [
                for (final range in scale.intervals.reversed)
                  Row(
                    children: [
                      SizedBox(
                        width: 120,
                        child: Text(
                          range == scale.intervals.last || !scale.continuous
                              ? t(
                                  '${lang.number(range.minimum)} to ${lang.number(range.maximum)}',
                                  '${lang.number(range.minimum)} à ${lang.number(range.maximum)}',
                                )
                              : t(
                                  '${lang.number(range.minimum)} to under ${lang.number(range.maximum)}',
                                  '${lang.number(range.minimum)} à moins de ${lang.number(range.maximum)}',
                                ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Text(range.title, style: context.type.titleSmall),
                        ),
                      ),
                      if (manages && scale.continuous && range.id != null)
                        IconButton(
                          tooltip: t('Edit', 'Modifier'),
                          iconSize: 18,
                          onPressed: () => bench.act('range', on: range.id),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      if (manages && scale.removable(range))
                        IconButton(
                          tooltip: t('Remove', 'Retirer'),
                          iconSize: 18,
                          onPressed: () => _command(
                            context,
                            title: t('Remove “${range.title}”?', 'Retirer « ${range.title} » ?'),
                            detail: t(
                              'The range below will cover its marks.',
                              'L’intervalle du dessous couvrira ses notes.',
                            ),
                            word: t('Remove', 'Retirer'),
                            body: {'action': 'remove-interval', 'intervalId': range.id},
                          ),
                          icon: const Icon(Icons.delete_outline),
                        ),
                    ],
                  ),
              ]),
            ],
          ),
          if (scale.intervals.isNotEmpty)
            SectionCard(
              t('Try a mark', 'Essayer une note'),
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 110,
                      child: TextField(
                        onChanged: (value) => _try.value = value,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(hintText: lang.number(scale.maximum / 2)),
                      ),
                    ),
                    const SizedBox(width: Gap.md),
                    Expanded(
                      child: LWatch(() {
                        final text = _try();
                        return Semantics(
                          liveRegion: true,
                          child: Text(
                            text.trim().isEmpty
                                ? ''
                                : scale.lookup(text)?.title ??
                                      t('Not on this scale', 'Hors de ce barème'),
                            style: context.type.titleSmall,
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _command(
    BuildContext context, {
    required String title,
    required String detail,
    required String word,
    required Json body,
    bool gone = false,
  }) async {
    final session = context.session;
    final t = context.t;
    final sure = await confirm(
      context,
      title: title,
      detail: detail,
      action: word,
      danger: body['action'] != 'convert',
    );
    if (!sure || !context.mounted) return;
    final done = await runNow(
      context,
      () => session.run('configure-grade-scale', {
        'id': widget.scale.id,
        'expectedRevision': widget.scale.revision,
        ...body,
      }, touches: _touches),
      done: t('Done.', 'C’est fait.'),
    );
    if (done && gone) widget.bench.close();
  }
}

/// "0 to 20" for a scale given as raw data.
String scaleSpan(Json scale, Lang lang, Translate t) => t(
  '${lang.number(scale.n('minScore') ?? 0)} to ${lang.number(scale.n('maxScore') ?? 0)}',
  '${lang.number(scale.n('minScore') ?? 0)} à ${lang.number(scale.n('maxScore') ?? 0)}',
);
