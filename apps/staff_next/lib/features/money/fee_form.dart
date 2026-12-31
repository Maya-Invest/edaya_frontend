import 'dart:convert';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/money.dart';
import '../../core/scope.dart';
import '../setup/reference_lists.dart' show shorten;
import '../shared/list_bench.dart';
import 'accounts.dart';
import 'fee_words.dart';
import 'payment_form.dart';

const _touches = ['fees', 'money'];

/// One share of a fee while it is typed.
typedef _Share = ({String label, String percent, String due});

/// The shares travel as one text, so a reload brings them back.
String _pack(List<_Share> shares) => jsonEncode([
  for (final s in shares) [s.label, s.percent, s.due],
]);

List<_Share> _unpack(Object? value) => value is! String || value.isEmpty
    ? const []
    : [
        for (final row in jsonDecode(value) as List)
          if (row case [final String label, final String percent, final String due])
            (label: label, percent: percent, due: due),
      ];

/// Hundredths of a percent, so three thirds add up exactly.
int? _points(String text) {
  final match = RegExp(r'^(\d{1,3})(?:[.,](\d{1,2}))?$').firstMatch(text.trim());
  if (match == null) return null;
  final points = int.parse(match[1]!) * 100 + int.parse((match[2] ?? '').padRight(2, '0'));
  return points < 1 || points > 10000 ? null : points;
}

String _percent(int points) =>
    points % 100 == 0 ? '${points ~/ 100}' : (points / 100).toStringAsFixed(2);

/// Creates or edits a fee. Bills already made keep the terms they had.
Widget feeForm(BuildContext context, Bench bench, {Json? fee, required Json options}) {
  final t = context.t;
  final session = context.session;
  final work = context.work;
  final money = schoolMoney(work);
  final terms = fee?.obj('billingTerms') ?? const {};
  final before = fee?.obj('autoBilling') ?? const {'mode': 'off'};
  final parts = [
    for (final part in terms.list('installments'))
      (
        label: part.s('label'),
        percent: _percent(((part.n('percentage') ?? 0) * 100).round()),
        due: part.day('dueDate'),
      ),
  ];
  final single = terms.day('singleDueDate');
  final automates = automatesFees(work) && options['canConfigureAutomatic'] == true;
  final grades = {for (final g in options.list('gradeLevels')) g.id: g.s('label')};
  final placements = {
    for (final p in options.list('placementStatuses'))
      if (p['isActive'] != false) p.id: p.s('label'),
  };
  Set<String> chosen(String key) => {...before.strings(key)};
  bool matching(FormValues v) => automates && v['mode'] == 'matching';
  String? someone(Object? value, Map<String, String> known) {
    final ids = value! as Set<String>;
    return ids.isEmpty || !ids.every(known.containsKey)
        ? t('Choose at least one.', 'Choisissez au moins un élément.')
        : null;
  }

  return FormPanel.on(
    bench,
    title: fee == null ? t('New fee', 'Nouveaux frais') : t('Edit the fee', 'Modifier les frais'),
    subtitle: fee == null ? null : Text(fee.s('name')),
    submit: fee == null ? t('Create the fee', 'Créer les frais') : t('Save', 'Enregistrer'),
    draft: 'fee:${fee?.id ?? 'new'}',
    done: fee == null ? t('Fee created.', 'Frais créés.') : t('Fee saved.', 'Frais enregistrés.'),
    allowUnchanged: false,
    items: [
      if (fee != null)
        NoteItem(
          t(
            'Bills already made keep their price and dates. Only new bills follow what you change here.',
            'Les factures déjà créées gardent leur montant et leurs dates. Seules les nouvelles suivent ces changements.',
          ),
        ),
      TextItem('name', t('Name', 'Nom'), initial: fee?.s('name') ?? '', max: 200),
      PairItem(
        ChoiceItem(
          'category',
          t('Category', 'Catégorie'),
          initial: fee?.opt('category') ?? 'tuition',
          options: {for (final c in feeCategories) c: feeCategory(c, t)},
        ),
        TextItem(
          'shortName',
          t('Short name', 'Nom court'),
          initial: fee?.s('shortName') ?? '',
          required: false,
          max: 32,
          hint: t('Made from the name', 'Tiré du nom'),
        ),
      ),
      CustomItem(
        'price',
        t('Price', 'Montant'),
        initial: fee == null ? '' : money.input(fee.i('defaultPrice')),
        check: (value) => (money.parse('$value') ?? 0) > 0
            ? null
            : t('Enter an amount above zero.', 'Saisissez un montant supérieur à zéro.'),
        builder: (context, value, onChanged, _) => MoneyEntry(
          money: money,
          value: '$value',
          label: t('Price', 'Montant'),
          onChanged: onChanged,
        ),
      ),
      TextItem(
        'description',
        t('Description', 'Description'),
        initial: fee?.s('description') ?? '',
        required: false,
        max: 2000,
        lines: 2,
      ),
      HeadItem(t('When it is paid', 'Quand il est payé')),
      ChoiceItem(
        'plan',
        t('Payment', 'Paiement'),
        initial: parts.isEmpty ? 'once' : 'parts',
        options: {
          'once': t('In one go', 'En une fois'),
          'parts': t('In instalments', 'En plusieurs versements'),
        },
      ),
      DateItem(
        'due',
        t('Due date', 'Échéance'),
        initial: single,
        required: false,
        when: (v) => v['plan'] == 'once' || single.isNotEmpty,
      ),
      CustomItem(
        'parts',
        t('Instalments', 'Versements'),
        when: (v) => v['plan'] == 'parts',
        initial: _pack(parts),
        check: (value) {
          final shares = _unpack(value);
          if (shares.isEmpty) {
            return t('Add at least one instalment.', 'Ajoutez au moins un versement.');
          }
          if (shares.any((s) => s.label.trim().isEmpty)) {
            return t('Name every instalment.', 'Nommez chaque versement.');
          }
          final points = [for (final s in shares) _points(s.percent)];
          if (points.contains(null)) {
            return t('Each share goes from 0.01 to 100 %.', 'Chaque part va de 0,01 à 100 %.');
          }
          if (points.nonNulls.fold(0, (a, b) => a + b) != 10000) {
            return t('The shares must add up to 100 %.', 'Les parts doivent totaliser 100 %.');
          }
          return shares.any((s) => s.due.isNotEmpty && !isDay(s.due))
              ? t('Check the due dates.', 'Vérifiez les échéances.')
              : null;
        },
        builder: (context, value, onChanged, values) => _Shares(
          _unpack(value),
          money: money,
          price: money.parse(values.s('price')),
          onChanged: (shares) => onChanged(_pack(shares)),
        ),
      ),
      HeadItem(t('Who is billed', 'Qui est facturé')),
      if (!automates)
        NoteItem(
          t(
            'Billing: ${feeMode({'autoBilling': before}, t).toLowerCase()}. Setting up automatic billing needs the right to bill every student.',
            'Facturation : ${feeMode({'autoBilling': before}, t).toLowerCase()}. La facturation automatique demande le droit de facturer tous les élèves.',
          ),
        )
      else ...[
        ChoiceItem(
          'mode',
          t('Create the bills', 'Créer les factures'),
          initial: before.opt('mode') ?? 'off',
          options: {
            'off': t('By hand', 'À la main'),
            'all': t('Every student', 'Tous les élèves'),
            'matching': t('Some students', 'Certains élèves'),
          },
        ),
        NoteItem(
          t(
            'As soon as you save, every student concerned who does not have this fee yet is billed. New students are billed when they join. Existing bills do not change.',
            'Dès l’enregistrement, chaque élève concerné qui n’a pas encore ces frais est facturé. Les nouveaux élèves le sont à leur arrivée. Les factures existantes ne changent pas.',
          ),
          tone: Tone.warn,
          when: (v) => v['mode'] != 'off',
        ),
        ToggleItem(
          'anyGrade',
          t('Every level', 'Tous les niveaux'),
          initial: before['gradeLevelIds'] == null,
          when: matching,
        ),
        CustomItem(
          'grades',
          t('Levels', 'Niveaux'),
          initial: chosen('gradeLevelIds'),
          when: (v) => matching(v) && v['anyGrade'] != true,
          check: (value) => someone(value, grades),
          builder: (context, value, onChanged, _) =>
              Checklist(options: grades, value: value! as Set<String>, onChanged: onChanged),
        ),
        ToggleItem(
          'anyPlacement',
          t('Every placement status', 'Tous les statuts de placement'),
          help: t(
            'For example new, repeating or scholarship students.',
            'Par exemple nouveaux, redoublants ou boursiers.',
          ),
          initial: before['placementStatusIds'] == null,
          when: matching,
        ),
        CustomItem(
          'placements',
          t('Placement statuses', 'Statuts de placement'),
          initial: chosen('placementStatusIds'),
          when: (v) => matching(v) && v['anyPlacement'] != true,
          check: (value) => someone(value, placements),
          builder: (context, value, onChanged, _) =>
              Checklist(options: placements, value: value! as Set<String>, onChanged: onChanged),
        ),
      ],
    ],
    onSubmit: (values) async {
      final name = values.s('name');
      final inParts = values['plan'] == 'parts';
      final mode = values.opt('mode') ?? 'off';
      final body = {
        'id': fee?.id ?? values.s(PanelForm.identity),
        if (fee == null) ...{
          'academicYearId': work.yearId,
          'currency': money.currency,
          'status': 'active',
        },
        'name': name,
        'shortName': values.opt('shortName') ?? shorten(name),
        'category': values.s('category'),
        'description': values.opt('description'),
        'defaultPrice': money.parse(values.s('price')),
        'billingTerms': {
          'kind': 'one_time',
          'singleDueDate': !inParts || single.isNotEmpty ? values.opt('due') : null,
          'installments': [
            if (inParts)
              for (final s in _unpack(values['parts']))
                {
                  'label': s.label.trim(),
                  'percentage': _points(s.percent)! / 100,
                  'dueDate': s.due.isEmpty ? null : s.due,
                },
          ],
        },
        // Left out when nothing is automatic, so people without the right to
        // automate can still edit the fee.
        if (automates && (mode != 'off' || before['mode'] != 'off'))
          'autoBilling': {
            'mode': mode,
            if (mode == 'matching') ...{
              'gradeLevelIds': values['anyGrade'] == true
                  ? null
                  : (values['grades']! as Set<String>).toList(),
              'placementStatusIds': values['anyPlacement'] == true
                  ? null
                  : (values['placements']! as Set<String>).toList(),
            },
          },
      };
      if (!money.supported) {
        throw Refusal(
          t(
            'Choose the school currency in the school profile first.',
            'Choisissez d’abord la devise dans la fiche de l’école.',
          ),
        );
      }
      await session.run(
        fee == null ? 'create-catalog-service' : 'update-catalog-service',
        body,
        touches: _touches,
      );
    },
  );
}

class _Shares extends StatelessWidget {
  const _Shares(this.shares, {required this.money, required this.price, required this.onChanged});
  final List<_Share> shares;
  final FinanceAmount money;
  final int? price;
  final ValueChanged<List<_Share>> onChanged;

  /// Equal shares, the last one taking what does not divide.
  void _split(BuildContext context, int count) {
    final t = context.t;
    final each = 10000 ~/ count;
    onChanged([
      for (var i = 0; i < count; i++)
        (
          label: shares.elementAtOrNull(i)?.label ?? t('Instalment ${i + 1}', 'Versement ${i + 1}'),
          percent: _percent(i == count - 1 ? 10000 - each * (count - 1) : each),
          due: shares.elementAtOrNull(i)?.due ?? '',
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang.code;
    final points = shares.fold(0, (sum, s) => sum + (_points(s.percent) ?? 0));
    void put(int index, _Share share) =>
        onChanged([for (final (i, s) in shares.indexed) i == index ? share : s]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(t('Equal shares:', 'Parts égales :'), style: context.type.bodySmall),
            for (final count in const [2, 3, 4, 6, 9])
              ActionChip(label: Text('$count'), onPressed: () => _split(context, count)),
          ],
        ),
        for (final (i, share) in shares.indexed)
          Padding(
            key: ValueKey(i),
            padding: const EdgeInsets.only(top: Gap.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Text(
                    value: share.label,
                    hint: t('Name', 'Nom'),
                    label: t('Name of instalment ${i + 1}', 'Nom du versement ${i + 1}'),
                    onChanged: (v) => put(i, (label: v, percent: share.percent, due: share.due)),
                  ),
                ),
                const SizedBox(width: Gap.sm),
                SizedBox(
                  width: 92,
                  child: _Text(
                    value: share.percent,
                    suffix: '%',
                    label: t('Share of instalment ${i + 1}', 'Part du versement ${i + 1}'),
                    onChanged: (v) => put(i, (label: share.label, percent: v, due: share.due)),
                    note: price == null || _points(share.percent) == null
                        ? null
                        : '≈ ${money.format((price! * _points(share.percent)! / 10000).round(), lang)}',
                  ),
                ),
                const SizedBox(width: Gap.sm),
                SizedBox(
                  width: 158,
                  child: Semantics(
                    label: t('Due date of instalment ${i + 1}', 'Échéance du versement ${i + 1}'),
                    child: DateField(
                      value: share.due,
                      onChanged: (v) =>
                          put(i, (label: share.label, percent: share.percent, due: v)),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: t('Remove instalment ${i + 1}', 'Retirer le versement ${i + 1}'),
                  onPressed: () => onChanged([
                    for (final (n, s) in shares.indexed)
                      if (n != i) s,
                  ]),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
          ),
        const SizedBox(height: Gap.sm),
        Row(
          children: [
            TextButton.icon(
              onPressed: () => onChanged([
                ...shares,
                (
                  label: t('Instalment ${shares.length + 1}', 'Versement ${shares.length + 1}'),
                  percent: points < 10000 ? _percent(10000 - points) : '',
                  due: '',
                ),
              ]),
              icon: const Icon(Icons.add, size: 17),
              label: Text(t('Add an instalment', 'Ajouter un versement')),
            ),
            const Spacer(),
            if (shares.isNotEmpty)
              Semantics(
                liveRegion: true,
                child: Text(
                  t('Total ${_percent(points)} %', 'Total ${_percent(points)} %'),
                  style: context.type.titleSmall!.copyWith(
                    fontFeatures: tabular,
                    color: points == 10000 ? context.ed.ok : context.ed.danger,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// A short field inside a row, which follows the value it is given.
class _Text extends StatefulWidget {
  const _Text({
    required this.value,
    required this.label,
    required this.onChanged,
    this.hint,
    this.suffix,
    this.note,
  });
  final String value, label;
  final String? hint, suffix, note;
  final ValueChanged<String> onChanged;

  @override
  State<_Text> createState() => _TextState();
}

class _TextState extends State<_Text> {
  late final _field = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_Text before) {
    super.didUpdateWidget(before);
    if (widget.value != _field.text) _field.text = widget.value;
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    child: TextField(
      controller: _field,
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        isDense: true,
        hintText: widget.hint,
        suffixText: widget.suffix,
        helperText: widget.note,
        helperMaxLines: 2,
      ),
    ),
  );
}
