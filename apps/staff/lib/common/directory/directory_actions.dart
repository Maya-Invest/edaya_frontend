import 'dart:async';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/services/table_preferences.dart';
import 'package:edaya_staff/services/csv.dart';
import 'directory_controller.dart';
import 'package:edaya_staff/router/destination.dart';
import '../controllers/latest_read.dart';
import 'grid_fields.dart';

typedef DirectoryCommand = ({String label, bool? checked, VoidCallback? run});

/// Supply all data columns in display order. Name and View remain available
/// regardless of stored preferences. Only field keys persist, never row data.
mixin DirectoryActions on DirectoryController {
  Map<String, Field> columns(StaffLabels labels);
  Set<String> get defaultColumns;

  late final _prefs = TablePreferences(
    work,
    classId == null ? kind.name : 'classStudents',
    columns(const StaffLabels('en')).keys.toList(),
    defaults: defaultColumns,
  );
  late final _visible = own(LxVar(_prefs.read()));
  Set<String> get visible => _visible.value;
  final _choosing = LxVar(false);
  bool get choosing => _choosing.value;
  void customize() => _choosing.value = !choosing;
  void saveColumns(Set<String> keys) {
    _visible.value = keys;
    _prefs.save(keys);
  }

  void toggleColumn(String key) => saveColumns(
    visible.contains(key) ? ({...visible}..remove(key)) : {...visible, key},
  );
  @override
  List<Field> fields(StaffLabels labels) {
    final standard = super.fields(labels);
    return [
      standard.first,
      for (final e in columns(labels).entries)
        if (visible.contains(e.key)) e.value,
      standard.last,
    ];
  }

  final _selecting = LxVar(false);
  final _checked = LxVar<Map<String, Json>>({}, isSensitive: true);
  @override
  Set<String>? get selection => selecting ? _checked.value.keys.toSet() : null;
  @override
  bool get selecting => _selecting.value;
  @override
  bool checked(String id) => _checked.value.containsKey(id);
  @override
  void publish(Batch value) {
    final previous = _checked.value;
    if (previous.isNotEmpty) {
      final loaded = {for (final row in value.records) row['id']: row};
      _checked.value = {
        for (final entry in previous.entries)
          if (loaded.containsKey(entry.key))
            entry.key: loaded[entry.key]!
          else if (value.offset < value.total)
            entry.key: entry.value,
      };
    }
    super.publish(value);
  }

  bool get allVisible =>
      data?.records.isNotEmpty == true &&
      data!.records.every((r) => checked(r['id']));
  void select(bool active) => Levit.batch(() {
    _selecting.value = active;
    _checked.value = {};
  });
  @override
  Future<void> invalidate() {
    if (selecting) select(true);
    return super.invalidate();
  }

  @override
  void toggleRow(Json row) {
    final checked = _checked.value;
    if (!selecting) return;
    final String key = row['id'];
    _checked.value = checked.containsKey(key)
        ? ({...checked}..remove(key))
        : {...checked, key: row};
  }

  @override
  void toggleVisible() {
    final rows = data?.records;
    if (!selecting || rows == null) return;
    final checked = {..._checked.value};
    final remove = allVisible;
    for (final row in rows) {
      if (remove) {
        checked.remove(row['id']);
      } else {
        checked[row['id']] = row;
      }
    }
    _checked.value = checked;
  }

  final _exporting = LxVar(false);
  final _error = LxVar(false);
  bool get exporting => _exporting.value;
  bool get showActionsBar => choosing || selecting || exporting || exportError;
  bool get exportError => _error.value;
  List<DirectoryCommand> extraCommands(StaffLabels labels) => const [];
  void chooseAction(String action, StaffLabels labels) {
    switch (action) {
      case 'columns':
        customize();
      case 'select':
        select(!selecting);
      case 'export':
        unawaited(export(labels, selected: false));
      default:
        chooseOption(action);
    }
  }

  Future<void> export(StaffLabels labels, {required bool selected}) async {
    if (exporting || !current || !work.can(kind.permission)) return;
    final queryAtStart = request(0);
    final columns = fields(labels)..removeLast();
    final records = <String, Json>{};
    _exporting.value = true;
    _error.value = false;
    try {
      if (selected) {
        if (data == null || !selecting) return;
        records.addAll(_checked.value);
      } else {
        final complete = await latestRead<bool>('export', (task) async {
          int offset = 0;
          while (true) {
            final page = await fetch({...queryAtStart, 'offset': offset}, task);
            task.throwIfCancelled();
            if (!current || !work.can(kind.permission)) return false;
            final before = records.length;
            for (final row in page.records) {
              records[row['id']] = row;
            }
            offset += page.records.length;
            if (offset >= page.total) return true;
            if (records.length == before) {
              throw const FormatException('Non-advancing page');
            }
          }
        });
        if (complete != true) return;
      }
      if (records.isEmpty || !current) return;
      downloadCsv('${kind.name}${selected ? '-selected' : ''}.csv', [
        columns.map((f) => f.name),
        for (final row in records.values) columns.map((f) => f.text(row)),
      ]);
    } catch (_) {
      if (current) _error.value = true;
    } finally {
      if (current) _exporting.value = false;
    }
  }
}

class DirectoryActionsMenu extends LView<DirectoryController> {
  const DirectoryActionsMenu({super.key});
  @override
  Widget buildView(BuildContext context, DirectoryController controller) {
    final c = controller as DirectoryActions;
    final t = context.t;
    final labels = context.labels;
    final fields = c.query.fields;
    final students = c.kind == Destination.students;
    final list = c.showingList;
    final selecting = c.selecting;
    final exportable = !c.exporting && c.data?.records.isNotEmpty == true;
    final sorts = c.sorts;
    final extra = c.extraCommands(labels);
    return PopupMenuButton<VoidCallback>(
      tooltip: t('Actions du tableau', 'Table actions'),
      icon: const Icon(Icons.more_horiz),
      onSelected: (run) => run(),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: () => c.chooseAction('columns', labels),
          child: Text(t('Colonnes', 'Columns')),
        ),
        PopupMenuItem(
          value: () => c.chooseAction('select', labels),
          child: Text(
            selecting
                ? t('Quitter la sélection', 'Exit selection')
                : t('Sélectionner', 'Select rows'),
          ),
        ),
        PopupMenuItem(
          value: () => c.chooseAction('export', labels),
          enabled: exportable,
          child: Text(t('Exporter les résultats CSV', 'Export matching CSV')),
        ),
        const PopupMenuDivider(),
        if (students)
          PopupMenuItem(
            value: () => c.chooseAction('view', labels),
            child: Text(list ? t('Tableau', 'Table') : t('Liste', 'List')),
          ),
        for (final item in extra)
          if (item.checked == null)
            PopupMenuItem(
              value: item.run,
              enabled: item.run != null,
              child: Text(item.label),
            )
          else
            CheckedPopupMenuItem(
              value: item.run,
              checked: item.checked!,
              enabled: item.run != null,
              child: Text(item.label),
            ),
        for (final sort in sorts)
          CheckedPopupMenuItem(
            value: () => c.chooseAction(sort, labels),
            checked: fields['sort'] == sort,
            child: Text(
              "${t('Trier par', 'Sort by')} ${sortLabel(context, sort)}${fields['sort'] == sort
                  ? fields['sortDir'] == 'desc'
                        ? ' ↓'
                        : ' ↑'
                  : ''}",
            ),
          ),
      ],
    );
  }
}

class DirectoryActionsBar extends LView<DirectoryController> {
  const DirectoryActionsBar({super.key});
  @override
  Widget buildView(BuildContext context, DirectoryController controller) {
    final c = controller as DirectoryActions;
    final t = context.t;
    final labels = context.labels;
    final count = c.selection?.length ?? 0;
    final visible = c.visible;
    final columns = c.columns(labels);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        if (c.choosing)
          DeskGroup([
            for (final e in columns.entries)
              FilterChip(
                label: Text(e.value.name),
                selected: visible.contains(e.key),
                onSelected: (_) => c.toggleColumn(e.key),
              ),
            TextButton(
              onPressed: () => c.saveColumns(c.defaultColumns),
              child: Text(t('Par défaut', 'Defaults')),
            ),
            TextButton(
              onPressed: c.customize,
              child: Text(t('Terminer', 'Done')),
            ),
          ]),
        if (c.selecting)
          DeskGroup([
            Text(t('Sélection : $count', '$count selected')),
            TextButton(
              onPressed: c.toggleVisible,
              child: Text(
                c.allVisible
                    ? t('Désélectionner la page', 'Deselect visible')
                    : t('Sélectionner la page', 'Select visible'),
              ),
            ),
            TextButton(
              onPressed: count > 0 ? () => c.select(true) : null,
              child: Text(t('Effacer', 'Clear')),
            ),
            OutlinedButton(
              onPressed: count > 0 && c.data != null && !c.exporting
                  ? () => c.export(labels, selected: true)
                  : null,
              child: Text(
                t('Exporter la sélection CSV', 'Export selected CSV'),
              ),
            ),
            TextButton(
              onPressed: () => c.select(false),
              child: Text(t('Terminer', 'Done')),
            ),
          ]),
        if (c.exporting) const LinearProgressIndicator(),
        if (c.exportError)
          Text(
            t(
              'Export interrompu. Réessayez.',
              'Export interrupted. Try again.',
            ),
            style: TextStyle(color: context.colors.error),
          ),
      ],
    );
  }
}

String sortLabel(BuildContext context, String key) => switch (key) {
  'roster' => context.t('ordre du registre', 'roster order'),
  'name' => context.t('nom', 'name'),
  'class' => context.t('classe', 'class'),
  'role' => context.t('fonction', 'role'),
  'classes' => context.t('classes', 'classes'),
  'average' => context.t('moyenne', 'average'),
  'attendance' => context.t('présence', 'attendance'),
  'assignments' => context.t('affectations', 'assignments'),
  'relation' => context.t('lien', 'relationship'),
  'phone' => context.t('téléphone', 'phone'),
  'students' => context.t('élèves', 'students'),
  _ => context.t('statut', 'status'),
};
