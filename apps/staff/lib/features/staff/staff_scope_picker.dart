import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/permission_profiles/permission_labels.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'staff_access.dart';
import 'staff_controller.dart';
import 'staff_scope_controller.dart';

class StaffScopePicker extends LScopedView<StaffScopeController> {
  const StaffScopePicker({
    super.key,
    required this.policy,
    required this.values,
    this.labels = const {},
    required this.onChanged,
  });
  final ScopePolicy policy;
  final Map<String, String> labels;
  final List<Json> values;
  final ValueChanged<List<Json>> onChanged;
  @override
  void onConfigureScope(LevitScope scope) => scope.put<StaffScopeController>(
    () => StaffScopeController(
      scope.find<StaffController>(),
      policy,
      values,
      onChanged,
      labels,
    ),
  );
  @override
  Widget buildView(BuildContext context, StaffScopeController controller) {
    final c = controller;
    final t = context.t;
    final label = PermissionLabels(context.labels.language).scope;
    final kind = c.grain;
    final all = t('Tous', 'All');
    Widget picker(
      String kind,
      List<Json> items,
      String? value,
      ValueChanged<String?> change, {
      bool optional = false,
    }) => DropdownButtonFormField<String>(
      key: ValueKey((kind, c.grade)),
      isExpanded: true,
      initialValue: value ?? '',
      decoration: InputDecoration(labelText: label(kind)),
      items: [
        DropdownMenuItem(
          value: '',
          child: Text(optional ? all : t('Choisir', 'Choose')),
        ),
        for (final item in items)
          DropdownMenuItem(
            value: item['id'],
            child: Text(item['name'], overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => change(v == '' ? null : v),
    );
    final options = switch (kind) {
      'student' => c.students,
      'class_group' => c.classes,
      'grade_level' => c.grades,
      _ => const <Json>[],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        DeskGroup([
          for (final key in policy.grains)
            ChoiceChip(
              label: Text(label(key)),
              selected: kind == key,
              onSelected: (_) => c.edit(key),
            ),
        ]),
        if (c.selections.isNotEmpty)
          DeskGroup([
            for (final row in c.selections)
              InputChip(
                label: Text(
                  [
                    label(ScopePolicy.grain(row)),
                    row['kind'] == 'all' ? all : c.label(row),
                  ].join(' · '),
                ),
                onDeleted: () => c.remove(row),
              ),
          ]),
        if (kind != null) ...[
          if (c.allowAll)
            CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              value: c.all,
              onChanged: (_) => c.toggleAll(),
              title: Text('$all · ${label(kind)}'),
            ),
          if (!c.all) ...[
            if (kind == 'student')
              TextField(
                controller: c.search,
                onChanged: c.find,
                decoration: InputDecoration(
                  labelText: t('Rechercher un élève', 'Search students'),
                ),
              ),
            if (c.loading)
              const LinearProgressIndicator()
            else if (c.failed)
              TextButton(
                onPressed: c.load,
                child: Text(t('Réessayer', 'Retry')),
              )
            else if (kind == 'subject') ...[
              picker('grade_level', c.grades, c.grade, c.setGrade),
              if (c.grade != null) ...[
                picker(
                  'subject',
                  c.subjects,
                  c.subject,
                  c.setSubject,
                  optional: true,
                ),
                picker(
                  'class_group',
                  c.classes,
                  c.group,
                  c.setClass,
                  optional: !policy.requireClass,
                ),
                OutlinedButton(
                  onPressed: c.addSubject ? c.add : null,
                  child: Text(t('Ajouter la sélection', 'Add selection')),
                ),
              ],
            ] else ...[
              if (options.isEmpty) Text(t('Aucun résultat', 'No matches')),
              DeskGroup([
                for (final item in options)
                  FilterChip(
                    label: Text(item['name'] ?? name(item)),
                    selected: c.selected(item['id']),
                    onSelected: (_) => c.toggle(item['id']),
                  ),
              ]),
              if (kind == 'student' && c.more)
                TextButton(
                  onPressed: () => c.load(append: true),
                  child: Text(t('Afficher plus', 'Show more')),
                ),
            ],
          ],
        ],
      ],
    );
  }
}
