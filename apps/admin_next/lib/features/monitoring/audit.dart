import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/labels.dart';
import '../../core/listing.dart';
import '../../core/models.dart';
import '../../core/nav.dart';
import '../../core/scope.dart';
import '../../ui/controls.dart';
import '../../ui/lang.dart';
import '../../ui/records.dart';
import '../../ui/theme.dart';
import '../../ui/workbench.dart';
import '../shared/listing_bench.dart';
import '../shared/people.dart';

class AuditController extends ListingController<AuditEntry> {
  AuditController(super.session, super.nav) : super(path: '/audit');

  @override
  String idOf(AuditEntry item) => item.id;

  @override
  Future<ListPage<AuditEntry>> load(Map<String, String> query, int offset) async {
    String? text(String key) {
      final value = query[key]?.trim();
      return value == null || value.isEmpty ? null : value;
    }

    final result = await session.api.listActivity({
      'offset': offset,
      'limit': pageSize + 1,
      'schoolId': ?text('schoolId'),
      'actorId': ?text('actorId'),
      'action': ?text('action'),
      'outcome': ?oneOf(query['outcome'], const ['succeeded', 'failed', 'denied']),
      'from': ?utcBound(query['from']),
      'to': ?utcBound(query['to'], end: true),
    });
    return probe([for (final row in result.items) AuditEntry(row)], offset);
  }
}

class AuditPage extends StatelessWidget {
  const AuditPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<AuditController>.put(
    () => AuditController(context.session, context.nav),
    autoWatch: false,
    builder: (context, c) => ListingBench<AuditEntry>(
      controller: c,
      title: context.t('Admin activity', 'Activité administrative'),
      description: context.t(
        'What operators changed or looked at. Entries cannot be edited.',
        'Ce que les opérateurs ont modifié ou consulté. Les entrées ne sont pas modifiables.',
      ),
      filters: (context) => [
        ChoiceFilter<String>(
          label: context.t('Action', 'Action'),
          value: c.filterOrNull('action'),
          options: {
            for (final code in actionLabels.keys) code: context.action(code),
            if (c.filterOrNull('action') case final custom? when !actionLabels.containsKey(custom))
              custom: custom,
          },
          onChanged: (value) => c.setFilter({'action': value}),
        ),
        _ActorFilter(
          value: c.filterOrNull('actorId'),
          onChanged: (value) => c.setFilter({'actorId': value}),
        ),
        SchoolFilter(
          value: c.filterOrNull('schoolId'),
          onChanged: (value) => c.setFilter({'schoolId': value}),
        ),
        ChoiceFilter<String>(
          label: context.t('Outcome', 'Résultat'),
          value: oneOf(c.filterOrNull('outcome'), const ['succeeded', 'failed', 'denied']),
          options: {
            for (final code in const ['succeeded', 'failed', 'denied']) code: context.word(code),
          },
          onChanged: (value) => c.setFilter({'outcome': value}),
        ),
        PeriodFilter(
          from: c.filterOrNull('from'),
          to: c.filterOrNull('to'),
          onChanged: (from, to) => c.setFilter({'from': from, 'to': to}),
        ),
      ],
      emptyTitle: context.t('No activity recorded yet', 'Aucune activité consignée'),
      emptyIcon: Icons.history,
      groupOf: (row) => context.lang.longDay(row.createdAt),
      labelOf: (row) => '${context.action(row.action)}, ${context.lang.dateTime(row.createdAt)}',
      columns: [
        Col(
          label: context.t('Time', 'Heure'),
          width: 64,
          cell: (context, row) => Text(
            context.lang.time(row.createdAt),
            style: context.type.bodyMedium!.copyWith(
              color: context.ed.muted,
              fontFeatures: tabular,
            ),
          ),
        ),
        Col(
          label: context.t('Action', 'Action'),
          flex: 5,
          cell: (context, row) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.action(row.action),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.titleSmall,
              ),
              OperatorName(row.actorId, style: context.type.bodySmall),
            ],
          ),
        ),
        Col(
          label: context.t('School', 'École'),
          flex: 3,
          from: 640,
          cell: (context, row) =>
              SchoolName(row.schoolId, fallback: context.t('Platform', 'Plateforme')),
        ),
        Col(
          label: context.t('Outcome', 'Résultat'),
          width: 112,
          cell: (context, row) => context.status(row.outcome),
        ),
      ],
      panel: (context, row, _) => row == null
          ? null
          : Inspector(
              key: ValueKey(row.id),
              title: context.action(row.action),
              status: [context.status(row.outcome)],
              onClose: c.close,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if ((row.reason ?? '').isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: Gap.sm),
                      padding: const EdgeInsets.fromLTRB(14, 11, 14, 13),
                      decoration: BoxDecoration(
                        color: context.ed.wash,
                        borderRadius: BorderRadius.circular(Corner.control),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.t('Reason given', 'Motif indiqué'),
                            style: context.type.labelSmall,
                          ),
                          const SizedBox(height: 3),
                          SelectableText(row.reason!, style: context.type.bodyMedium),
                        ],
                      ),
                    ),
                  Facts([
                    (context.t('When', 'Date'), context.lang.dateTime(row.createdAt)),
                    (context.t('By', 'Par'), OperatorName(row.actorId)),
                    (context.t('Account ID', 'Identifiant du compte'), CopyableId(row.actorId)),
                    (context.t('School', 'École'), SchoolLink(row.schoolId)),
                    (context.t('Record type', 'Type d’élément'), row.resourceType),
                    (context.t('Record ID', 'Identifiant'), CopyableId(row.resourceId)),
                    (context.t('Action code', 'Code de l’action'), CopyableId(row.action)),
                  ]),
                  const SizedBox(height: Gap.sm),
                  PanelLink(
                    icon: Icons.person_search_outlined,
                    label: context.t(
                      'Everything by this person',
                      'Tout ce qu’a fait cette personne',
                    ),
                    onTap: () => c.setFilter({'actorId': row.actorId}),
                  ),
                ],
              ),
            ),
    ),
  );
}

/// Operators by name when permitted, by id otherwise.
class _ActorFilter extends StatelessWidget {
  const _ActorFilter({required this.value, required this.onChanged});
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final directory = context.directory;
    final label = context.t('Operator', 'Opérateur');
    if (!context.session.can('USER_READ')) {
      return TextFilter(
        label: context.t('Operator ID', 'Identifiant opérateur'),
        value: value,
        onChanged: onChanged,
      );
    }
    final people = directory.operatorsBySubject;
    return ChoiceFilter<String>(
      label: label,
      value: value,
      options: {
        ...people,
        if (value != null && !people.containsKey(value))
          value!: directory.isOutsider(value) ? outsiderName(context, value!) : value!,
      },
      onChanged: onChanged,
    );
  });
}
