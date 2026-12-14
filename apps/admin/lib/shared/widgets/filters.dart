import 'package:flutter/material.dart';
import '../../app/workspace_controller.dart';
import '../../app/feature_view.dart';
import '../../routing/routes.dart';
import '../widgets/components.dart';
import '../localization/labels.dart';

mixin FilterDraft on FeatureController {
  late final Map<String, String> _draft = {...q};
  void updateFilter(String key, String value) => _draft[key] = value;
  String filterValue(String key) => _draft[key] ?? '';
  Map<String, String> applyFilters() => {..._draft}
    ..removeWhere(
      (key, value) =>
          value.trim().isEmpty ||
          const {'previous', 'offset', 'until'}.contains(key),
    );
}
mixin FilterPanel<C extends FeatureController> on FeatureView<C> {
  Widget filterPanel(String group) {
    final draft = controller as FilterDraft;
    return Panel(
      children: [
        row([
          for (final e in filters(q, group).entries)
            InputChip(
              label: Text('${label(s, e.key)} · ${label(s, e.value)}'),
              onDeleted: () => go({
                e.key: null,
                'offset': null,
                'previous': null,
                'until': null,
              }),
            ),
          TextButton(
            onPressed: () => go({'tab': q['tab']}, clear: true),
            child: Text(t('Clear all', 'Tout effacer')),
          ),
        ]),
        ExpansionTile(
          key: ValueKey(location.listUri),
          title: Text(t('Filters', 'Filtres')),
          tilePadding: EdgeInsets.zero,
          children: [
            row([
              for (final key in ['schoolId', 'from', 'to', ...textKeys(group)])
                SizedBox(
                  width: 220,
                  child: TextFormField(
                    initialValue: draft.filterValue(key),
                    decoration: InputDecoration(
                      labelText: label(s, key),
                      hintText: ['from', 'to'].contains(key)
                          ? 'YYYY-MM-DD'
                          : null,
                    ),
                    onChanged: (v) => draft.updateFilter(key, v),
                  ),
                ),
              for (final e in filterOptions(group).entries)
                SizedBox(
                  width: 220,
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
              action(t('Filter', 'Filtrer'), () {
                go(draft.applyFilters(), clear: true);
              }, primary: true),
            ]),
          ],
        ),
      ],
    );
  }
}
