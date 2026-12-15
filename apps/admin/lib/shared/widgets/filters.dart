import '../../design/edaya.dart';
import 'package:flutter/material.dart';
import '../../app/workspace_controller.dart';
import '../../app/feature_view.dart';
import '../../routing/routes.dart';
import 'components.dart';
import 'date_range.dart';
import '../localization/labels.dart';

mixin FilterDraft on FeatureController {
  late final Map<String, String> _draft = {...q};
  void updateFilter(String key, String value) => _draft[key] = value;
  String filterValue(String key) => _draft[key] ?? '';
  Map<String, String> applyFilters() => {..._draft}
    ..removeWhere(
      (key, value) =>
          value.trim().isEmpty ||
          const {'previous', 'offset'}.contains(key) ||
          (key == 'until' && filterValue('to') != q['to']),
    );
}
mixin FilterPanel<C extends FeatureController> on FeatureView<C> {
  bool _expanded = false;
  Widget filterPanel(String group) {
    return row([
      Semantics(
        expanded: _expanded,
        child: OutlinedButton.icon(
          onPressed: () => setState(() => _expanded = !_expanded),
          icon: Icon(
            _expanded ? Icons.expand_less : Icons.filter_list,
            size: Desk.icon,
          ),
          label: Text(t('Filters', 'Filtres')),
        ),
      ),
      for (final e in filters(q, group).entries)
        InputChip(
          label: Text('${label(s, e.key)} · ${label(s, e.value)}'),
          onDeleted: () => go({
            e.key: null,
            'offset': null,
            'previous': null,
            if (e.key == 'to') 'until': null,
          }),
        ),
      if (filters(q, group).isNotEmpty)
        TextButton(
          onPressed: () => go({'tab': q['tab']}, clear: true),
          child: Text(t('Clear all', 'Tout effacer')),
        ),
    ]);
  }

  Widget? filterFields(String group) {
    if (!_expanded) return null;
    final draft = controller as FilterDraft;
    final from = draft.filterValue('from');
    final to = draft.filterValue('to');
    return Padding(
      padding: const EdgeInsets.only(top: Desk.related),
      child: Panel(
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final scaled = MediaQuery.textScalerOf(context).scale(14) > 16;
              // One to three equal tracks. Allow the longest translated
              // facet to fit before adding a track.
              final tracks = scaled
                  ? 1
                  : ((box.maxWidth + Desk.related) /
                            (Desk.facet + Desk.related))
                        .floor()
                        .clamp(1, 3);
              final width =
                  (box.maxWidth - (tracks - 1) * Desk.related) / tracks;
              return Wrap(
                spacing: Desk.related,
                runSpacing: Desk.group,
                children: [
                  for (final key in ['schoolId', ...textKeys(group)])
                    SizedBox(
                      key: PageStorageKey(key),
                      width: width,
                      child: TextFormField(
                        initialValue: draft.filterValue(key),
                        style: Theme.of(context).textTheme.bodyMedium,
                        decoration: InputDecoration(
                          isDense: false,
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          labelText: label(s, key),
                        ),
                        onChanged: (v) => draft.updateFilter(key, v),
                      ),
                    ),
                  for (final e in filterOptions(group).entries)
                    SizedBox(
                      width: width,
                      child: choice(
                        label(s, e.key),
                        draft.filterValue(e.key),
                        {
                          '': t('All', 'Tous'),
                          for (final item in e.value) item: label(s, item),
                        },
                        (v) => draft.updateFilter(e.key, v),
                      ),
                    ),
                ],
              );
            },
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Desk.related,
            runSpacing: Desk.related,
            children: [
              row([
                OutlinedButton.icon(
                  icon: const Icon(Icons.date_range_outlined),
                  label: Text(
                    [
                      t('Date range (UTC)', 'Période (UTC)'),
                      if (from.isNotEmpty || to.isNotEmpty)
                        "${from.isEmpty ? '…' : from} – ${to.isEmpty ? '…' : to}",
                    ].join('\n'),
                  ),
                  onPressed: () async {
                    final range = await dialog<(String, String)>(
                      DateRangeDialog(s, filterDate(from), filterDate(to)),
                    );
                    if (active && range != null) {
                      setState(() {
                        draft.updateFilter('from', range.$1);
                        draft.updateFilter('to', range.$2);
                      });
                    }
                  },
                ),
                if (from.isNotEmpty || to.isNotEmpty)
                  IconButton(
                    tooltip: t('Clear dates', 'Effacer les dates'),
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() {
                      draft.updateFilter('from', '');
                      draft.updateFilter('to', '');
                    }),
                  ),
              ]),
              action(t('Filter', 'Filtrer'), () {
                go(draft.applyFilters(), clear: true);
              }, primary: true),
            ],
          ),
        ],
      ),
    );
  }
}
