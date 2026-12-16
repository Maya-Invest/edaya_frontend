import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/status_badge.dart';
import 'package:edaya_staff/common/directory/grid_fields.dart';

class _PersonRow extends DataGridRow {
  _PersonRow(this.person, List<Field> fields)
    : super(
        cells: [
          for (final (i, f) in fields.indexed)
            DataGridCell<String>(columnName: '$i', value: f.text(person)),
        ],
      );
  final Json person;
}

/// Syncfusion rendering adapter. Its owning controller supplies each snapshot.
class GridSource extends DataGridSource {
  GridSource(this.directory, {this.actions});
  final DirectoryController directory;
  final Widget Function(Json)? actions;
  List<DataGridRow> _rows = [];
  List<Field> _fields = [];
  @override
  List<DataGridRow> get rows => _rows;

  void update(List<Json> people, List<Field> fields) {
    _fields = fields;
    _rows = [for (final person in people) _PersonRow(person, fields)];
    notifyDataSourceListeners();
  }

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    final person = (row as _PersonRow).person;
    return DataGridRowAdapter(
      cells: [
        for (final (i, cell) in row.getCells().indexed)
          LSelectorBuilder(
            () => (
              current: directory.highlighted == person['id'],
              checked: directory.checked(person['id']),
              selecting: directory.selecting,
            ),
            (state) => Builder(
              builder: (context) => ColoredBox(
                color: state.checked || state.current
                    ? context.colors.selectionFill
                    : Colors.transparent,
                child: DeskGridCell(
                  field: _fields[i].role,
                  detailed: _fields.any((field) => field.role.detailed),
                  identity: i == 0,
                  child: switch (_fields[i].role) {
                    DeskField.status => statusBadge(context, person),
                    DeskField.actions when state.selecting => Checkbox(
                      semanticLabel: name(person),
                      value: state.checked,
                      onChanged: (_) => directory.toggleRow(person),
                    ),
                    DeskField.actions =>
                      actions?.call(person) ??
                          TextButton(
                            onPressed: () => directory.open(person),
                            child: Text(
                              cell.value,
                              semanticsLabel: '${cell.value} ${name(person)}',
                            ),
                          ),
                    DeskField.person => InkWell(
                      onTap: () => state.selecting
                          ? directory.toggleRow(person)
                          : directory.open(person),
                      child: Row(
                        children: [
                          ExcludeSemantics(
                            child: CircleAvatar(
                              radius: 14,
                              backgroundColor: context.colors.selectionFill,
                              child: Text(
                                [person['firstName'], person['lastName']]
                                    .whereType<String>()
                                    .map((s) => s.trim().characters.take(1))
                                    .join()
                                    .toUpperCase(),
                                style: context.type.bodySmall!.copyWith(
                                  color: context.colors.selectionInk,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: Desk.related),
                          Expanded(child: Text(cell.value)),
                          if (person['academicBadge'] != null)
                            academicBadge(context, person),
                        ],
                      ),
                    ),
                    _ => Text(cell.value),
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}
