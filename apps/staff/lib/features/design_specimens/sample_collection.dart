import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:levit_flutter/levit_flutter.dart';

typedef StudentSample = ({int id, String name, String room, int amount});

class SampleCollectionController extends LevitController {
  SampleCollectionController(this.source);
  final SampleCollectionController? source;
  final _rows = LxVar<List<StudentSample>>([
    (id: 1, name: 'Aminata Mariam Koné-Diabaté', room: '6e A', amount: 1250000),
    (id: 2, name: 'Issa Traoré', room: '6e B', amount: 0),
    (id: 3, name: 'Fatou Bamba', room: '6e A', amount: 800000),
  ]);
  late final search = own(TextEditingController());
  late final name = own(TextEditingController());
  final _query = LxVar('');
  final _room = LxVar('');
  final _table = LxVar(true);
  final _selecting = LxVar(false);
  final _selected = LxVar<Set<int>>({});
  final _order = LxVar((0, true));
  final _columns = LxVar<Set<int>>({0, 1, 2});
  final _profile = LxVar<int?>(null);
  final _editing = LxVar<int?>(null);
  final _history = <int>[];
  final _error = LxVar(false);

  bool get table => _table.value;
  bool get selecting => _selecting.value;
  Set<int> get selection => _selected.value;
  Set<int> get columns => _columns.value;
  (int, bool) get order => _order.value;
  String get room => _room.value;
  bool get invalid => _error.value;
  int? get editing => _editing.value;
  bool get hasPrevious => _history.isNotEmpty;
  List<StudentSample> get all => source?.all ?? _rows.value;
  StudentSample? get profile =>
      all.where((s) => s.id == _profile.value).firstOrNull;
  List<StudentSample> get rows {
    final (column, ascending) = order;
    final query = _query.value;
    final group = room;
    final visible = all
        .where(
          (s) =>
              s.name.toLowerCase().contains(query) &&
              (group.isEmpty || s.room == group),
        )
        .toList();
    visible.sort(
      (a, b) =>
          (ascending ? 1 : -1) *
          switch (column) {
            2 => a.amount.compareTo(b.amount),
            1 => a.room.compareTo(b.room),
            _ => a.name.compareTo(b.name),
          },
    );
    return visible;
  }

  void filter(String value) {
    _query.value = value.trim().toLowerCase();
    clear();
  }

  void toggleGroup(String value) => group(room == value ? null : value);
  void group(String? value) {
    _room.value = value ?? '';
    clear();
  }

  void toggleTable() => _table.value = !table;
  void sort(int i) => _order.value = (i, order.$1 != i || !order.$2);
  void column(int i) {
    _columns.value = columns.contains(i)
        ? ({...columns}..remove(i))
        : {...columns, i};
    if (!columns.contains(order.$1)) _order.value = (0, true);
  }

  void toggleSelection() {
    _selecting.value = !selecting;
    clear();
  }

  void clear() => _selected.value = {};
  void selectAll() => _selected.value = rows.map((s) => s.id).toSet();
  void select(int id) => _selected.value = selection.contains(id)
      ? ({...selection}..remove(id))
      : {...selection, id};
  void inspect(int id) {
    if (source != null) {
      source!.inspect(id);
      return;
    }
    if (selecting) {
      select(id);
      return;
    }
    if (_profile.value == id) return;
    if (_profile.value != null) _history.add(_profile.value!);
    _profile.value = id;
  }

  void close() {
    _history.clear();
    _profile.value = null;
  }

  void back() => _profile.value = _history.removeLast();
  void edit(StudentSample row) {
    name.text = row.name;
    _editing.value = row.id;
  }

  void cancel() {
    _editing.value = null;
    _error.value = false;
  }

  void save() {
    if (name.text.trim().isEmpty) {
      _error.value = true;
      return;
    }
    _rows.value = [
      for (final s in all)
        if (s.id == editing)
          (id: s.id, name: name.text.trim(), amount: s.amount, room: s.room)
        else
          s,
    ];
    cancel();
  }
}

class SampleCollection extends LScopedView<SampleCollectionController> {
  const SampleCollection({super.key, this.source});
  final SampleCollectionController? source;
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<SampleCollectionController>(
        () => SampleCollectionController(source),
      );
  @override
  Widget buildView(
    BuildContext context,
    SampleCollectionController controller,
  ) {
    final c = controller;
    final t = context.t;
    final related = source != null;
    final list = c.rows;
    final profile = c.profile;
    final money = NumberFormat.simpleCurrency(
      locale: context.labels.language,
      name: 'XOF',
      decimalDigits: 0,
    );
    final labels = [
      t('Élève', 'Student'),
      t('Classe', 'Class'),
      t('Montant', 'Amount'),
    ];
    Widget heading(int i) => TextButton(
      onPressed: () => c.sort(i),
      style: TextButton.styleFrom(
        padding: i == 0 ? null : EdgeInsets.zero,
        alignment: i == 2 ? Alignment.centerRight : Alignment.centerLeft,
      ),
      child: Text(
        c.order.$1 == i ? '${labels[i]} ${c.order.$2 ? '↑' : '↓'}' : labels[i],
      ),
    );
    final table =
        c.table &&
        Desk.showGrid(
          MediaQuery.sizeOf(context).width,
          5,
          MediaQuery.textScalerOf(context),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Text(
          related
              ? t('Élèves associés', 'Related students')
              : t('Élèves', 'Students'),
          style: context.type.titleMedium,
        ),
        DeskCollectionToolbar(
          filter: DeskFilterMenu(
            label: t('Filtrer', 'Filter'),
            active: c.room.isEmpty ? 0 : 1,
            children: [
              for (final group in ['6e A', '6e B'])
                MenuItemButton(
                  leadingIcon: Icon(c.room == group ? Icons.check : null),
                  onPressed: () => c.toggleGroup(group),
                  child: Text(group),
                ),
            ],
          ),
          resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
          reset: c.room.isNotEmpty ? () => c.group(null) : null,
          search: DeskSearchField(
            field: c.search,
            label: t('Rechercher', 'Search'),
            submit: c.filter,
            onChanged: c.filter,
          ),

          summary: list.length == 1
              ? t('1 fiche', '1 record')
              : t('${list.length} fiches', '${list.length} records'),
          menu: PopupMenuButton<VoidCallback>(
            tooltip: t('Actions du tableau', 'Table actions'),
            onSelected: (command) => command(),
            icon: const Icon(Icons.more_horiz),
            itemBuilder: (_) => [
              if (!related) ...[
                PopupMenuItem(
                  value: c.toggleTable,
                  child: Text(
                    c.table ? t('Liste', 'List') : t('Tableau', 'Table'),
                  ),
                ),
                PopupMenuItem(
                  value: c.toggleSelection,
                  child: Text(
                    c.selecting
                        ? t('Terminer', 'Done')
                        : t('Sélectionner', 'Select'),
                  ),
                ),
                const PopupMenuDivider(),
              ],
              for (final i in [1, 2])
                CheckedPopupMenuItem(
                  value: () => c.column(i),
                  checked: c.columns.contains(i),
                  child: Text(labels[i]),
                ),
            ],
          ),
        ),
        if (c.selecting)
          DeskGroup([
            Text('${c.selection.length}'),
            TextButton(
              onPressed: c.selectAll,
              child: Text(t('Tout sélectionner', 'Select all')),
            ),
            TextButton(onPressed: c.clear, child: Text(t('Effacer', 'Clear'))),
          ]),
        if (table)
          Row(
            children: [
              if (c.selecting) const SizedBox(width: kMinInteractiveDimension),
              for (int i = 0; i < labels.length; i++)
                if (c.columns.contains(i))
                  Expanded(flex: i == 0 ? 2 : 1, child: heading(i)),
              if (!related) const SizedBox(width: kMinInteractiveDimension),
            ],
          )
        else
          DeskGroup([
            for (int i = 0; i < labels.length; i++)
              if (c.columns.contains(i)) heading(i),
          ]),
        if (list.isEmpty) Text(t('Aucun résultat', 'No matches')),
        for (final row in list) ...[
          const Divider(height: 1),
          Row(
            children: [
              if (c.selecting)
                Checkbox(
                  value: c.selection.contains(row.id),
                  onChanged: (_) => c.select(row.id),
                ),
              Expanded(
                flex: 2,
                child: TextButton(
                  style: TextButton.styleFrom(alignment: Alignment.centerLeft),
                  onPressed: () => c.inspect(row.id),
                  child: Text(row.name),
                ),
              ),
              if (table && c.columns.contains(1))
                Expanded(child: Text(row.room)),
              if (table && c.columns.contains(2))
                Expanded(
                  child: Text(
                    money.format(row.amount),
                    textAlign: TextAlign.end,
                  ),
                ),
              if (!related && row.id != 2)
                IconButton(
                  tooltip: t('Modifier', 'Edit'),
                  onPressed: () => c.edit(row),
                  icon: const Icon(Icons.edit_outlined, size: Desk.icon),
                )
              else if (table && !related)
                const SizedBox(width: kMinInteractiveDimension),
            ],
          ),
          if (!table)
            DeskGroup([
              if (c.columns.contains(1)) Text(row.room),
              if (c.columns.contains(2)) Text(money.format(row.amount)),
            ]),
          if (c.editing == row.id) ...[
            TextField(
              autofocus: true,
              controller: c.name,
              onSubmitted: (_) => c.save(),
              decoration: InputDecoration(
                labelText: t('Nom', 'Name'),
                errorText: c.invalid
                    ? t('Champ obligatoire.', 'Required.')
                    : null,
              ),
            ),
            DeskGroup([
              TextButton(
                onPressed: c.cancel,
                child: Text(t('Annuler', 'Cancel')),
              ),
              FilledButton(
                onPressed: c.save,
                child: Text(t('Enregistrer', 'Save')),
              ),
            ]),
          ],
        ],
        if (profile != null)
          DeskPanel(
            children: [
              DeskGroup([
                if (c.hasPrevious) BackButton(onPressed: c.back),
                Text(profile.name, style: context.type.titleMedium),
                CloseButton(onPressed: c.close),
              ]),
              SelectableText(
                '${profile.room} · ${money.format(profile.amount)}',
              ),
              SampleCollection(source: c),
            ],
          ),
      ],
    );
  }
}
