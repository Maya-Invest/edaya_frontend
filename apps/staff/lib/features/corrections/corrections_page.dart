import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'correction_diff.dart';
import 'corrections_controller.dart';
part 'correction_review.dart';

class CorrectionsPage extends LScopedView<CorrectionsController> {
  const CorrectionsPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) => scope.put<CorrectionsController>(
    () => CorrectionsController(scope.find<AppShellController>()),
  );
  @override
  Widget buildView(BuildContext context, CorrectionsController controller) {
    final c = controller;
    final t = context.t, l = context.labels;
    Widget page(bool review) => StaffScrollPage(
      key: ValueKey(review ? c.id : null),
      child: DeskPage(
        title: review && c.row != null ? l.workflow(c.row!['workflow']) : null,
        reading: review,
        primary: review
            ? DeskGroup([
                if (c.parent != null)
                  IconButton(
                    onPressed: c.busy ? null : c.back,
                    tooltip: t('Précédente', 'Previous'),
                    icon: const Icon(Icons.arrow_back),
                  ),
                TextButton(
                  onPressed: c.busy ? null : c.close,
                  child: Text(t('Toutes les demandes', 'All requests')),
                ),
                if (c.hasNext)
                  OutlinedButton(
                    onPressed: c.busy || c.loadingMore ? null : c.next,
                    child: Text(
                      c.moreError
                          ? t('Réessayer', 'Retry')
                          : t('Demande suivante', 'Next pending'),
                    ),
                  ),
              ])
            : null,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            if (c.success)
              Semantics(
                liveRegion: true,
                child: Text(t('Demande traitée.', 'Request processed.')),
              ),
            if (!review) const _Filters(),
            result(context, c, (data) {
              if (review && data.detail != null) return const _Review();
              if (data.batch.items.isEmpty) {
                return DeskEmpty(
                  c.filtered || c.search.text.isNotEmpty
                      ? t(
                          'Aucune demande correspondante',
                          'No matching requests',
                        )
                      : t(
                          'Aucune correction en attente',
                          'No pending corrections',
                        ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in data.batch.items) ...[
                    const Divider(height: 1),
                    _Request(item, key: ValueKey(item['id'])),
                  ],
                  if (data.batch.more)
                    Center(
                      child: OutlinedButton(
                        onPressed: c.loadingMore ? null : c.more,
                        child: Text(
                          c.moreError
                              ? t('Réessayer', 'Retry')
                              : t('Charger la suite', 'Load more'),
                        ),
                      ),
                    ),
                ],
              );
            }),
          ],
        ),
      ),
    );
    return StaffLayers(
      panel: c.id == null ? null : page(true),
      onClose: c.close,
      child: page(false),
    );
  }
}

class _Filters extends LView<CorrectionsController> {
  const _Filters();
  @override
  Widget buildView(BuildContext context, CorrectionsController c) {
    final t = context.t, l = context.labels;
    Widget select(
      String key,
      String title,
      String current,
      Map<String, String> options,
    ) {
      return SizedBox(
        width: 220,
        child: DropdownButtonFormField<String>(
          key: ValueKey((key, current)),
          initialValue: current,
          isExpanded: true,
          decoration: InputDecoration(labelText: title),
          itemHeight: null,
          items: [
            for (final e in {
              ...options,
              if (!options.containsKey(current)) current: current,
            }.entries)
              DropdownMenuItem(
                value: e.key,
                child: Text(
                  e.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) => c.filter(key, value),
        ),
      );
    }

    final fields = {
      'classGroupId': t('Classe', 'Class'),
      'teacherSubjectId': t('Enseignant', 'Teacher'),
      'studentId': t('Élève', 'Student'),
    };
    final columns = {
      'target': t('Élèves et classe', 'Students and class'),
      'requester': t('Enseignant', 'Teacher'),
      'workflow': t('Catégorie', 'Category'),
      'submitted': t('Date de dépôt', 'Submission time'),
      'status': t('Statut', 'Status'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        DeskCollectionToolbar(
          search: DeskSearchField(
            field: c.search,
            label: t('Rechercher', 'Search'),
            onChanged: c.typeSearch,
            submit: c.searchNow,
          ),
          resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
          reset:
              (c.advancedCount +
                      (c.status == 'pending' ? 0 : 1) +
                      (c.workflow.isEmpty ? 0 : 1)) >
                  0
              ? c.reset
              : null,
          filter: DeskFilterMenu(
            label: t('Filtrer', 'Filter'),
            active:
                c.advancedCount +
                (c.status == 'pending' ? 0 : 1) +
                (c.workflow.isEmpty ? 0 : 1),
            children: [
              DeskFilterPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Desk.inset,
                  children: [
                    DeskGroup([
                      select(
                        'workflow',
                        t('Catégorie', 'Category'),
                        c.workflow,
                        {
                          '': l.workflow(''),
                          for (final key in correctionWorkflows)
                            key: l.workflow(key),
                        },
                      ),
                      select('status', t('Statut', 'Status'), c.status, {
                        for (final key in correctionStatuses) key: l.state(key),
                      }),
                      if (c.period != null)
                        select('periodId', t('Période', 'Period'), c.period!, {
                          for (final p in c.periods) p['id']: p['name'],
                        }),
                      for (final e in fields.entries)
                        select(e.key, e.value, c.query[e.key] ?? '', {
                          '': t('Tous', 'All'),
                          for (final option in rows(
                            c.data?.batch.filters[correctionFilters[e.key]] ??
                                [],
                          ))
                            option['value']: option['label'],
                        }),
                      for (final (controller, title) in [
                        (c.start, t('Du', 'From')),
                        (c.end, t('Au', 'To')),
                      ])
                        SizedBox(
                          width: 180,
                          child: TextField(
                            controller: controller,
                            keyboardType: TextInputType.datetime,
                            onSubmitted: (_) => c.dates(),
                            decoration: InputDecoration(
                              labelText: title,
                              hintText: t('AAAA-MM-JJ', 'YYYY-MM-DD'),
                            ),
                          ),
                        ),
                      OutlinedButton(
                        onPressed: c.dates,
                        child: Text(t('Appliquer les dates', 'Apply dates')),
                      ),
                    ]),
                    if (c.datesError)
                      Text(
                        t(
                          'Vérifiez les dates et leur ordre.',
                          'Check the dates and their order.',
                        ),
                        style: TextStyle(color: context.colors.error),
                      ),
                  ],
                ),
              ),
            ],
          ),
          summary: c.data == null
              ? null
              : context.labels.resultCount(c.data!.batch.total),
          menu: DeskCollectionMenu(
            label: t('Actions du tableau', 'Table actions'),
            commands: {t('Colonnes', 'Columns'): c.toggle},
          ),
        ),
        if (c.expanded)
          DeskPanel(
            children: [
              Text(
                t('Colonnes visibles', 'Visible columns'),
                style: context.type.titleSmall,
              ),
              DeskGroup([
                for (final e in columns.entries)
                  FilterChip(
                    label: Text(e.value),
                    selected: c.shows(e.key),
                    onSelected: (v) => c.show(e.key, v),
                  ),
              ]),
            ],
          ),
      ],
    );
  }
}

Widget _status(StaffLabels l, String status) => DeskStatus(
  l.state(status),
  tone: switch (status) {
    'pending' => DeskTone.warning,
    'published' || 'approved' => DeskTone.success,
    'approved_pending_publication' => DeskTone.info,
    'rejected' => DeskTone.danger,
    _ => DeskTone.neutral,
  },
);

class _Request extends LView<CorrectionsController> {
  const _Request(this.item, {super.key});
  final Json item;
  @override
  Widget buildView(BuildContext context, CorrectionsController c) {
    final l = context.labels;
    final people = rows(item['students']).map((s) => s['name']).join(', ');
    final parts = <String>{
      if (c.shows('workflow')) l.workflow(item['workflow']),
      if (c.shows('target')) ...[people, item['className']],
      if (c.shows('requester')) item['teacherName'],
      if (c.shows('submitted')) l.timestamp(item['createdAt']),
    }..removeAll(['', item['title']]);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => c.open(item['id']),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Desk.inset),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Desk.related,
                  children: [
                    DeskGroup([
                      Text(
                        item['title'] ?? '—',
                        style: context.type.titleSmall,
                      ),
                      if (c.shows('status')) _status(l, item['status']),
                    ]),
                    if (parts.isNotEmpty)
                      Text(parts.join(' · '), style: context.type.bodySmall),
                    for (final key in item['consequences'] ?? [])
                      Text(
                        l.consequence(key, short: true),
                        style: context.type.labelMedium,
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
