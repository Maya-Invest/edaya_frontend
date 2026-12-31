import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/nav.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/lookups.dart';
import 'accounts.dart';
import 'fee_words.dart';
import 'payment_form.dart';

/// Who already has a fee, by the id of what billed them.
Future<Map<String, String>> _holders(Workspace work, String feeId) async {
  final found = <String, String>{};
  var offset = 0;
  while (true) {
    final part = await work.client.listEntityByPublicName('student-service-enrollments', {
      ...work.financeScope,
      'status': 'active',
      'catalogServiceId': feeId,
      r'$limit': 500,
      r'$offset': offset,
    });
    for (final row in part) {
      found[row.s('studentId')] = row.id;
    }
    offset += part.length;
    if (part.length < 500) return found;
  }
}

Future<List<Json>> _classmates(Workspace work, String classId) async {
  final found = <Json>[];
  while (true) {
    final page = await work.client.runGetQuery('/core/directory/students', {
      'classGroupId': classId,
      'sort': 'name',
      'limit': 100,
      'offset': found.length,
    });
    final part = page.list('rows');
    found.addAll(part);
    if (part.isEmpty || found.length >= page.i('total')) return found;
  }
}

/// Bills a fee to a few students or to a whole class.
class AssignFee extends StatefulWidget {
  const AssignFee(this.bench, {super.key, this.fee});
  final Bench bench;

  /// Set when the form was opened from a fee.
  final Json? fee;

  @override
  State<AssignFee> createState() => _AssignFeeState();
}

class _AssignFeeState extends State<AssignFee> {
  String? _single;
  String _feeId = '';

  @override
  Widget build(BuildContext context) {
    final work = context.work;
    return FormRead<(List<Json>, List<Json>)>(
      widget.bench,
      load: () async {
        final book = context.book;
        final fees = widget.fee == null ? await loadFees(work) : [widget.fee!];
        final classes = work.can('CLASS_READ') ? await book.classes() : const <Json>[];
        return (
          [
            for (final f in fees)
              if (f['status'] == 'active') f,
          ],
          classes,
        );
      },
      builder: (context, data) => _form(context, data.$1, data.$2),
    );
  }

  bool _mayBill(Workspace work, Json student) =>
      work.forStudent('PAYMENT_RECORD', student.id, student.opt('classId'));

  Widget _form(BuildContext context, List<Json> fees, List<Json> classes) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final bench = widget.bench;
    final money = schoolMoney(work);
    if (fees.isEmpty || !work.can('STUDENT_READ')) {
      return Inspector(
        title: t('Bill a fee', 'Facturer des frais'),
        onClose: bench.endAction,
        child: Notice(
          fees.isEmpty
              ? t(
                  'No fee is in use this year. Create one in Fees first.',
                  'Aucun frais n’est en service cette année. Créez-en d’abord dans Frais scolaires.',
                )
              : t(
                  'Your access does not include the student list.',
                  'Vos droits ne donnent pas accès à la liste des élèves.',
                ),
          tone: Tone.warn,
        ),
      );
    }
    final byId = {for (final fee in fees) fee.id: fee};
    Json? chosen(FormValues values) => widget.fee ?? byId[values['fee']];
    final names = namesOf(classes);
    final wholeClass = classes.isNotEmpty;

    return FormPanel.on(
      bench,
      title: widget.fee == null
          ? t('Bill a fee', 'Facturer des frais')
          : t('Bill “${widget.fee!.s('name')}”', 'Facturer « ${widget.fee!.s('name')} »'),
      submit: t('Create the bills', 'Créer les factures'),
      draft: 'bill:${widget.fee?.id ?? ''}',
      done: t('Billed.', 'Facturation enregistrée.'),
      onDone: () => switch (_single) {
        final id? => context.nav.open('/finance/billing/${Uri.encodeComponent(id)}'),
        null => context.nav.go(Nav.link('/finance/billing', {'fee': _feeId, 'due': 'all'})),
      },
      items: [
        if (widget.fee == null)
          PickItem.of(
            'fee',
            t('Fee', 'Frais'),
            initial: fees.length == 1 ? fees.first.id : '',
            options: [
              for (final fee in fees)
                Pick(fee.id, fee.s('name'), money.format(fee.i('defaultPrice'), lang.code)),
            ],
          ),
        if (wholeClass)
          ChoiceItem(
            'who',
            t('Who pays it', 'Qui le paie'),
            initial: 'students',
            options: {
              'students': t('Chosen students', 'Élèves choisis'),
              'class': t('A whole class', 'Une classe entière'),
            },
          ),
        ManyItem(
          'students',
          t('Students', 'Élèves'),
          min: 1,
          when: (values) => values['who'] != 'class',
          search: (text) =>
              findStudents(work, text, classes: names, where: (row) => _mayBill(work, row)),
        ),
        if (wholeClass)
          PickItem.of(
            'class',
            t('Class', 'Classe'),
            when: (values) => values['who'] == 'class',
            options: [for (final c in classes) Pick(c.id, c.s('name'), c.opt('gradeName'))],
          ),
        ViewItem((context, values) {
          final fee = chosen(values);
          if (fee == null) return const SizedBox.shrink();
          final group = values['who'] == 'class' ? values.opt('class') : null;
          final picked = Map<String, String>.from(values['students'] as Map? ?? const {});
          if (group == null && picked.isEmpty) return const SizedBox.shrink();
          final price = money.parse(values.s('price')) ?? fee.i('defaultPrice');
          return Reads<(int, List<String>)>(
            key: ValueKey('${fee.id}|$group|${picked.keys.join(',')}'),
            topics: const ['money'],
            waiting: const LoadingState(),
            load: () async {
              final holders = await _holders(work, fee.id);
              if (group == null) {
                return (
                  picked.keys.where((id) => !holders.containsKey(id)).length,
                  [
                    for (final e in picked.entries)
                      if (holders.containsKey(e.key)) e.value,
                  ],
                );
              }
              final mates = [
                for (final s in await _classmates(work, group))
                  if (_mayBill(work, s)) s,
              ];
              return (
                mates.where((s) => !holders.containsKey(s.id)).length,
                [
                  for (final s in mates)
                    if (holders.containsKey(s.id)) personName(s),
                ],
              );
            },
            builder: (context, found) {
              final (count, already) = found;
              return Surface(
                padding: const EdgeInsets.all(Gap.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SumLine(
                      t(
                        '$count ${count == 1 ? 'bill' : 'bills'} of ${money.format(price, lang.code)}',
                        '$count facture${count > 1 ? 's' : ''} de ${money.format(price, lang.code)}',
                      ),
                      money.format(price * count, lang.code),
                      strong: true,
                    ),
                    if (already.isNotEmpty)
                      Text(
                        t(
                          'Already billed and left as is: ${already.join(', ')}.',
                          'Déjà facturés, laissés tels quels : ${already.join(', ')}.',
                        ),
                        style: context.type.bodySmall,
                      ),
                  ],
                ),
              );
            },
          );
        }),
        HeadItem(t('Only if it differs from the fee', 'Seulement si cela diffère du tarif')),
        CustomItem(
          'price',
          t('Another price', 'Autre montant'),
          initial: '',
          check: (value) => '$value'.trim().isEmpty || (money.parse('$value') ?? 0) > 0
              ? null
              : t('Enter an amount above zero.', 'Saisissez un montant supérieur à zéro.'),
          builder: (context, value, onChanged, _) => MoneyEntry(
            money: money,
            value: '$value',
            label: t('Another price', 'Autre montant'),
            onChanged: onChanged,
          ),
        ),
        DateItem('due', t('Another due date', 'Autre échéance'), required: false),
      ],
      onSubmit: (values) => _send(context, values, chosen(values)!),
    );
  }

  Future<void> _send(BuildContext context, FormValues values, Json fee) async {
    final t = context.lang.t;
    final session = context.session;
    final work = context.work;
    final money = schoolMoney(work);
    final form = values.s(PanelForm.identity);
    final wanted = values['who'] == 'class'
        ? [
            for (final s in await _classmates(work, values.s('class')))
              if (_mayBill(work, s)) s.id,
          ]
        : Map<String, String>.from(values['students']! as Map).keys.toList();
    final holders = await _holders(work, fee.id);
    final left = [
      for (final id in wanted)
        if (!holders.containsKey(id)) id,
    ];
    _feeId = fee.id;
    _single = null;
    // An earlier attempt of this same form already reached the server.
    final mine = [
      for (final id in wanted)
        if (holders[id]?.startsWith(form) ?? false) holders[id]!,
    ];
    if (left.isEmpty && mine.isEmpty) {
      throw Refusal(
        t('Everyone chosen already has this fee.', 'Tous les élèves choisis ont déjà ces frais.'),
      );
    }
    try {
      for (var i = 0; i < left.length; i += 100) {
        final batch = left.skip(i).take(100).toList();
        await session.runAll(
          'enroll-students-in-service',
          {
            // Each group of a hundred is one change of its own.
            'id': batch.length == wanted.length ? form : '$form-${batch.first}',
            'catalogServiceId': fee.id,
            'studentIds': batch,
            'priceOverride': ?money.parse(values.s('price')),
            'dueDate': ?values.opt('due'),
          },
          touches: const ['money', 'fees'],
        );
      }
    } catch (error) {
      if (errorCode(error) == 'ENROLLMENT_ACTIVE_EXISTS') {
        throw Refusal(
          t(
            'One of these students was billed meanwhile. Send again to bill the others.',
            'L’un de ces élèves vient d’être facturé. Renvoyez pour facturer les autres.',
          ),
        );
      }
      rethrow;
    }
    if (wanted.length == 1) _single = mine.firstOrNull ?? form;
  }
}
