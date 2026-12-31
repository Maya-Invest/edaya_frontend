import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/documents.dart';
import '../shared/list_bench.dart';
import 'accounts.dart';
import 'billing.dart' show chargeQuery;

typedef _Late = ({String source, String studentId, String name, int amount});

/// Prepares one reminder for each late account the filters keep.
class Reminders extends StatefulWidget {
  const Reminders(this.bench, {super.key});
  final Bench bench;

  @override
  State<Reminders> createState() => _RemindersState();
}

class _RemindersState extends State<Reminders> with LevitStateMixin {
  late final _outcome = own(LxVar<(int asked, List<String> refused)?>(null, isSensitive: true));

  /// Whose reminder is whose, by student.
  var _names = const <String, String>{};

  Future<List<_Late>> _load(Workspace work) async {
    final charges = await allCharges(work, {
      ...chargeQuery(ListQuery(widget.bench.filters.value))..remove('status'),
      'due': 'overdue',
    });
    final accounts = <String, _Late>{};
    for (final row in charges) {
      final late = row.i('overdue');
      if (late <= 0 || !moneyRight(work, 'PAYMENT_READ', row)) continue;
      final source =
          row.opt('accountId') ??
          'sya:${work.schoolId}:${row.s('studentId')}:${work.yearId}:${row.s('currency')}';
      accounts[source] = (
        source: source,
        studentId: row.s('studentId'),
        name: row.s('studentName'),
        amount: late + (accounts[source]?.amount ?? 0),
      );
    }
    return accounts.values.toList()..sort((a, b) => a.name.compareTo(b.name));
  }

  Future<void> _send(BuildContext context, List<_Late> late, String form) async {
    final session = context.session;
    final work = context.work;
    final locale = context.lang.code;
    var asked = 0;
    final names = {for (final a in late) a.source: a.name};
    final denied = <String>[];
    for (var i = 0; i < late.length; i += 50) {
      final answer = await session.run('request-document-issuance-batch', {
        'templateKey': 'payment-reminder.v1',
        'academicYearId': work.yearId,
        'locale': locale,
        'items': [
          for (final a in late.skip(i).take(50))
            {
              'sourceId': a.source,
              'studentId': a.studentId,
              'requestId': session.idFor('reminder:$form:${a.source}'),
            },
        ],
      });
      for (final row in answer.list('items')) {
        row['status'] == 'requested' ? asked++ : denied.add(names[row['sourceId']] ?? '—');
      }
    }
    _names = {for (final a in late) a.studentId: a.name};
    session.touch(const ['documents']);
    if (mounted) _outcome.value = (asked, denied);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final bench = widget.bench;
    return LWatch(() {
      if (_outcome() case (final asked, final denied)) return _Result(bench, asked, denied, _names);
      return FormRead<List<_Late>>(
        bench,
        load: () => _load(context.work),
        builder: (context, late) {
          if (late.isEmpty) {
            return Inspector(
              title: t('Payment reminders', 'Rappels de paiement'),
              onClose: bench.endAction,
              child: EmptyState(
                icon: Icons.task_alt,
                title: t('Nobody is late', 'Personne n’est en retard'),
                detail: t(
                  'No late bill fits the filters of the list.',
                  'Aucune facture en retard ne correspond aux filtres de la liste.',
                ),
              ),
            );
          }
          return FormPanel.on(
            bench,
            title: t('Payment reminders', 'Rappels de paiement'),
            subtitle: Text(
              t(
                '${late.length} late ${late.length == 1 ? 'account' : 'accounts'}, from the filters of the list',
                '${late.length} compte${late.length > 1 ? 's' : ''} en retard, selon les filtres de la liste',
              ),
            ),
            submit: t('Prepare ${late.length} PDF', 'Préparer ${late.length} PDF'),
            onDone: () {},
            items: [
              NoteItem(
                t(
                  'One PDF is prepared for each account, to print or hand over. Families are not notified.',
                  'Un PDF est préparé pour chaque compte, à imprimer ou à remettre. Les familles ne reçoivent aucun message.',
                ),
              ),
              ViewItem(
                (context, _) => Column(
                  children: [
                    for (final a in late)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(child: Text(a.name)),
                            Text(
                              context.money(a.amount),
                              style: context.type.titleSmall!.copyWith(fontFeatures: tabular),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            onSubmit: (values) => _send(context, late, values.s(PanelForm.identity)),
          );
        },
      );
    });
  }
}

class _Result extends StatelessWidget {
  const _Result(this.bench, this.asked, this.denied, this.names);
  final Bench bench;
  final int asked;
  final List<String> denied;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Inspector(
      cards: true,
      title: t('Payment reminders', 'Rappels de paiement'),
      onClose: bench.endAction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: Notice(
              t(
                '$asked ${asked == 1 ? 'reminder is' : 'reminders are'} being prepared.',
                asked == 1 ? '1 rappel est en préparation.' : '$asked rappels sont en préparation.',
              ),
              tone: Tone.ok,
              live: true,
            ),
          ),
          if (denied.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                t(
                  'Not prepared for: ${denied.join(', ')}. Open the bill to try one by one.',
                  'Non préparés pour : ${denied.join(', ')}. Ouvrez la facture pour réessayer un par un.',
                ),
                tone: Tone.warn,
              ),
            ),
          ],
          SectionCard(
            t('Their reminders', 'Leurs rappels'),
            children: [
              IssuedDocuments(
                where: {
                  'academicYearId': context.work.yearId,
                  'templateKey': 'payment-reminder.v1',
                },
                only: (row) => names.containsKey(row['studentId']),
                nameOf: (row) => names[row['studentId']],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
