import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../../core/uuid.dart';
import '../shared/list_bench.dart';

/// The class list and the ID cards of everyone it matches.
///
/// Cards are asked for fifty at a time. The ones that fail stay here to be
/// sent again, without a second card for the ones that worked.
class RosterDocuments extends StatefulWidget {
  const RosterDocuments({super.key, required this.classId, required this.bench});
  final String classId;
  final Bench bench;

  @override
  State<RosterDocuments> createState() => _RosterDocumentsState();
}

class _RosterDocumentsState extends State<RosterDocuments> with LevitStateMixin {
  final _requests = <String, String>{};
  late final _busy = own(false.lx);
  late final _left = own(LxVar<List<String>>(const []));

  Future<void> _roster(BuildContext context) => runNow(
    context,
    () async {
      _busy.value = true;
      try {
        await context.session.run(
          'request-document-issuance',
          {
            'templateKey': 'class-roster.v1',
            'sourceId': widget.classId,
            'classGroupId': widget.classId,
            'academicYearId': context.work.yearId,
            'locale': context.lang.code,
          },
          touches: const ['documents'],
        );
      } finally {
        if (mounted) _busy.value = false;
      }
    },
    done: context.t(
      'The class list is being prepared. Find it under Report cards → Documents.',
      'La liste de classe est en préparation. Retrouvez-la dans Bulletins → Documents.',
    ),
  );

  Future<void> _cards(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final session = context.session;
    final work = context.work;
    final lang = context.lang;
    _busy.value = true;
    var asked = 0;
    try {
      final pending = _left.value.isNotEmpty
          ? _left.value
          : (await work.client.runGetQuery('/core/directory/class-roster/member-ids', {
              'classGroupId': widget.classId,
              'q': widget.bench.filterOrNull('q'),
              'status': widget.bench.filterOrNull('status'),
            })).strings('studentIds').toSet().toList();
      if (pending.isEmpty) throw Refusal(lang.t('This list is empty.', 'Cette liste est vide.'));
      final failed = <String>[];
      for (var i = 0; i < pending.length; i += 50) {
        final batch = pending.skip(i).take(50).toList();
        final answer = await session.run('request-document-issuance-batch', {
          'templateKey': 'student-id-card.v1',
          'academicYearId': work.yearId,
          'locale': lang.code,
          'items': [
            for (final id in batch)
              {
                'sourceId': id,
                'studentId': id,
                'classGroupId': widget.classId,
                // Kept until the card is made, so asking again never makes two.
                'requestId': _requests.putIfAbsent(id, newUuid),
              },
          ],
        });
        final made = {
          for (final row in answer.list('items'))
            if (row['issuanceId'] != null) row['sourceId'],
        };
        asked += made.length;
        _requests.removeWhere((id, _) => made.contains(id));
        failed.addAll(batch.where((id) => !made.contains(id)));
        if (mounted) _left.value = [...failed, ...pending.skip(i + 50)];
      }
      showToast(
        messenger,
        failed.isEmpty
            ? asked == 1
                  ? lang.t(
                      '1 ID card is being prepared. Find it in the student’s Documents.',
                      '1 carte en préparation. Retrouvez-la dans les Documents de l’élève.',
                    )
                  : lang.t(
                      '$asked ID cards are being prepared. Find each one in the student’s Documents.',
                      '$asked cartes en préparation. Retrouvez-les dans les Documents de chaque élève.',
                    )
            : lang.t(
                '$asked cards requested, ${failed.length} not possible. A student needs a photo first.',
                '$asked cartes demandées, ${failed.length} impossibles. Il faut d’abord une photo.',
              ),
        tone: failed.isEmpty ? Tone.neutral : Tone.warn,
      );
    } catch (error) {
      showToast(messenger, describeError(error, lang.t), tone: Tone.danger);
    } finally {
      if (mounted) _busy.value = false;
    }
  }

  @override
  Widget build(BuildContext context) => Popover(
    width: 300,
    anchor: (context, toggle, open) => LWatch(
      () => OutlinedButton.icon(
        onPressed: _busy() ? null : toggle,
        icon: _busy() ? const Loader(size: 16) : const Icon(Icons.print_outlined, size: 18),
        label: Text(context.t('Print', 'Imprimer')),
      ),
    ),
    content: (context, close) => LWatch(
      () => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PopoverOption(
            autofocus: true,
            label: context.t('Class list', 'Liste de classe'),
            detail: context.t('One PDF for the whole class', 'Un PDF pour toute la classe'),
            onTap: () {
              close();
              _roster(this.context);
            },
          ),
          PopoverOption(
            label: _left().isEmpty
                ? context.t('ID cards', 'Cartes d’élève')
                : context.t(
                    'Try the ${_left().length} missing cards again',
                    'Relancer les ${_left().length} cartes manquantes',
                  ),
            detail: context.t('One per student in this list', 'Une par élève de cette liste'),
            onTap: () {
              close();
              _cards(this.context);
            },
          ),
        ],
      ),
    ),
  );
}
